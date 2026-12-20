import 'dart:async';

import 'package:equatable/equatable.dart';

import '../../core/constants/app_constants.dart';
import '../../core/realtime/realtime_gateway.dart';
import '../../core/utils/clock.dart';
import '../../features/emergency/domain/emergency_repository.dart';
import '../../features/settings/domain/app_settings.dart';
import '../../features/vessel_monitoring/domain/vessel_repository.dart';
import '../../features/vessel_monitoring/domain/vessel_status_policy.dart';
import '../models/activity_entry.dart';
import '../models/emergency_event.dart';
import '../models/telemetry.dart';
import '../models/vessel.dart';
import '../models/vessel_status.dart';

class FleetSnapshot extends Equatable {
  const FleetSnapshot({
    required this.vessels,
    required this.activities,
    required this.evaluatedAt,
  });

  /// Keyed by device id, in registry order.
  final Map<String, TrackedVessel> vessels;

  /// Newest first.
  final List<ActivityEntry> activities;
  final DateTime evaluatedAt;

  int count(VesselStatus status) =>
      vessels.values.where((v) => v.status == status).length;

  @override
  List<Object> get props => [vessels, activities, evaluatedAt];
}

/// Single source of truth for each vessel's *effective* status.
///
/// Combines the registry, live telemetry, open emergencies and the
/// configurable [VesselStatusPolicy], re-evaluating periodically because
/// STALE/OFFLINE depend on elapsed time rather than on new packets.
class FleetMonitor {
  FleetMonitor({
    required VesselRepository vessels,
    required EmergencyRepository emergencies,
    required SettingsRepository settings,
    required RealtimeGateway gateway,
    Clock clock = systemClock,
    Duration evaluationPeriod = AppConstants.statusEvaluationPeriod,
  })  : _vesselRepo = vessels,
        _emergencyRepo = emergencies,
        _settings = settings,
        _gateway = gateway,
        _clock = clock,
        _evaluationPeriod = evaluationPeriod;

  final VesselRepository _vesselRepo;
  final EmergencyRepository _emergencyRepo;
  final SettingsRepository _settings;
  final RealtimeGateway _gateway;
  final Clock _clock;
  final Duration _evaluationPeriod;

  final _snapshots = StreamController<FleetSnapshot>.broadcast();
  final _subscriptions = <StreamSubscription<Object?>>[];
  Timer? _timer;

  final _registry = <String, Vessel>{};
  final _latest = <String, Telemetry>{};

  /// device id → open emergency id.
  final _openEmergencies = <String, String>{};
  final _activities = <ActivityEntry>[];
  Map<String, TrackedVessel> _tracked = const {};
  FleetSnapshot? _current;
  bool _started = false;

  Stream<FleetSnapshot> get snapshots => _snapshots.stream;
  FleetSnapshot? get current => _current;

  Future<void> start() async {
    if (!_started) {
      _started = true;
      _subscriptions
        ..add(_vesselRepo.telemetryUpdates.listen(_onTelemetry))
        ..add(_emergencyRepo.updates.listen(_onEmergency))
        ..add(_settings.changes.listen((_) => _evaluate()))
        ..add(_gateway.linkStates.listen((state) {
          // Messages may have been missed while disconnected: resync.
          if (state == RealtimeLinkState.connected && _current != null) {
            unawaited(refresh().catchError((Object _) {}));
          }
        }));
      _timer = Timer.periodic(_evaluationPeriod, (_) => _evaluate());
    }
    await refresh();
  }

  /// Reloads the authoritative state from the backend.
  Future<void> refresh() async {
    final results = await Future.wait([
      _vesselRepo.loadFleet(),
      _emergencyRepo.fetchEmergencies(since: _clock()),
    ]);
    final fleet = results[0] as List<VesselRecord>;
    final emergencies = results[1] as List<EmergencyEvent>;

    _registry
      ..clear()
      ..addEntries(fleet.map((r) => MapEntry(r.vessel.deviceId, r.vessel)));
    for (final r in fleet) {
      final latest = r.latest;
      if (latest != null) _acceptLatest(latest);
    }
    _openEmergencies
      ..clear()
      ..addEntries(emergencies
          .where((e) => e.isOpen)
          .map((e) => MapEntry(e.deviceId, e.id)));

    if (_activities.isEmpty) {
      _activities.addAll(_latest.values.map(_activityFor));
      _activities.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    }
    _evaluate(force: true);
  }

  Future<void> dispose() async {
    _timer?.cancel();
    for (final s in _subscriptions) {
      await s.cancel();
    }
    // A broadcast close() only completes once every listener has cancelled;
    // do not block disposal on listeners that are torn down separately.
    unawaited(_snapshots.close());
  }

  void _acceptLatest(Telemetry t) {
    final previous = _latest[t.deviceId];
    if (previous == null || !t.receivedAt.isBefore(previous.receivedAt)) {
      _latest[t.deviceId] = t;
    }
  }

  void _onTelemetry(Telemetry t) {
    _registry.putIfAbsent(
      t.deviceId,
      () => Vessel(
        deviceId: t.deviceId,
        name: t.deviceId,
        registrationNumber: 'Unregistered',
        homePort: '—',
        ownerName: '—',
      ),
    );
    _acceptLatest(t);
    _addActivity(_activityFor(t));
    _evaluate();
  }

  void _onEmergency(EmergencyEvent e) {
    final wasOpen = _openEmergencies[e.deviceId] == e.id;
    if (e.isOpen) {
      _openEmergencies[e.deviceId] = e.id;
    } else if (wasOpen) {
      _openEmergencies.remove(e.deviceId);
    }
    final lastAction = e.actions.lastOrNull;
    if (lastAction != null && lastAction.type.isOperatorAction) {
      final by = lastAction.operatorName == null
          ? ''
          : ' by ${lastAction.operatorName}';
      _addActivity(ActivityEntry(
        id: '${e.id}-${lastAction.type.name}-${lastAction.timestamp}',
        kind: ActivityKind.emergencyUpdate,
        timestamp: lastAction.timestamp,
        deviceId: e.deviceId,
        vesselName: e.vesselName,
        message: '${lastAction.type.label}$by',
      ));
    }
    _evaluate();
  }

  ActivityEntry _activityFor(Telemetry t) => ActivityEntry(
        id: t.messageId,
        kind: t.isSos ? ActivityKind.sos : ActivityKind.gpsReport,
        timestamp: t.receivedAt,
        deviceId: t.deviceId,
        vesselName: _registry[t.deviceId]?.name ?? t.deviceId,
        message: t.isSos ? 'SOS packet received' : 'GPS position reported',
      );

  void _addActivity(ActivityEntry entry) {
    _activities.insert(0, entry);
    if (_activities.length > AppConstants.recentActivityLimit) {
      _activities.removeLast();
    }
  }

  void _evaluate({bool force = false}) {
    if (_snapshots.isClosed) return;
    final now = _clock();
    final policy = VesselStatusPolicy(_settings.current.thresholds);
    final next = <String, TrackedVessel>{};
    for (final vessel in _registry.values) {
      final latest = _latest[vessel.deviceId];
      final emergencyId = _openEmergencies[vessel.deviceId];
      final status = policy.evaluate(
        latest: latest,
        hasOpenEmergency: emergencyId != null,
        now: now,
      );
      final previous = _tracked[vessel.deviceId];
      if (previous != null &&
          previous.status != status &&
          status != VesselStatus.emergency) {
        _addActivity(ActivityEntry(
          id: '${vessel.deviceId}-status-${now.toIso8601String()}',
          kind: ActivityKind.statusChange,
          timestamp: now,
          deviceId: vessel.deviceId,
          vesselName: vessel.name,
          message: 'Status changed to ${status.label}',
        ));
      }
      // Reuse the previous instance when nothing changed so selectors on a
      // single vessel do not rebuild.
      final candidate = TrackedVessel(
        vessel: vessel,
        status: status,
        latest: latest,
        activeEmergencyId: emergencyId,
        nextReportDueAt: policy.nextReportDue(latest),
      );
      next[vessel.deviceId] = candidate == previous ? previous! : candidate;
    }

    final changed = force ||
        next.length != _tracked.length ||
        next.entries.any((e) => !identical(e.value, _tracked[e.key])) ||
        _current?.activities.firstOrNull != _activities.firstOrNull;
    _tracked = next;
    if (!changed) return;
    _current = FleetSnapshot(
      vessels: Map.unmodifiable(next),
      activities: List.unmodifiable(_activities),
      evaluatedAt: now,
    );
    _snapshots.add(_current!);
  }
}
