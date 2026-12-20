import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../features/emergency/domain/emergency_packet_processor.dart';
import '../../features/emergency/domain/emergency_workflow.dart';
import '../../shared/models/app_user.dart';
import '../../shared/models/emergency_event.dart';
import '../../shared/models/ground_station.dart';
import '../../shared/models/telemetry.dart';
import '../../shared/models/vessel.dart';
import '../realtime/realtime_gateway.dart';
import '../utils/clock.dart';

/// Backend logic that runs inside the app when there is no BlueHorizon
/// server: it stores packets, applies the SOS rules
/// ([EmergencyPacketProcessor]) and the operator workflow
/// ([EmergencyWorkflow]), and answers the same queries the REST API would.
///
/// Subclasses decide where packets come from: the simulator, or an MQTT
/// broker the transmitters publish to.
abstract class LocalMaritimeBackend implements RealtimeGateway {
  LocalMaritimeBackend({
    this.clock = systemClock,
    this.latency = Duration.zero,
  });

  @protected
  final Clock clock;

  /// Artificial delay for queries (makes loading states visible in demos).
  final Duration latency;

  final _processor = const EmergencyPacketProcessor();

  @protected
  final vessels = <String, Vessel>{};
  @protected
  final history = <String, List<Telemetry>>{};
  @protected
  final emergencies = <String, EmergencyEvent>{};
  @protected
  final stations = <String, GroundStationStatus>{};

  final _events = StreamController<RealtimeEvent>.broadcast();
  final _links = StreamController<RealtimeLinkState>.broadcast();
  RealtimeLinkState _linkState = RealtimeLinkState.disconnected;
  int _emergencyCounter = 0;

  // ---------------------------------------------------------------- gateway

  @override
  Stream<RealtimeEvent> get events => _events.stream;

  @override
  Stream<RealtimeLinkState> get linkStates => _links.stream;

  @override
  RealtimeLinkState get linkState => _linkState;

  @mustCallSuper
  Future<void> dispose() async {
    await _events.close();
    await _links.close();
  }

  // ------------------------------------------------------------ query API

  Future<void> _delay() => latency == Duration.zero
      ? Future<void>.value()
      : Future<void>.delayed(latency);

  Future<List<VesselRecord>> fetchFleet() async {
    await _delay();
    return [
      for (final v in vessels.values)
        VesselRecord(vessel: v, latest: history[v.deviceId]?.lastOrNull),
    ];
  }

  Future<List<Telemetry>> fetchHistory(
    String deviceId,
    DateTime from,
    DateTime to,
  ) async {
    await _delay();
    return (history[deviceId] ?? const <Telemetry>[])
        .where((t) => !t.receivedAt.isBefore(from) && !t.receivedAt.isAfter(to))
        .toList();
  }

  Future<List<EmergencyEvent>> fetchEmergencies({DateTime? since}) async {
    await _delay();
    return emergencies.values
        .where((e) => e.isOpen || since == null || e.receivedAt.isAfter(since))
        .toList();
  }

  Future<List<GroundStationStatus>> fetchGroundStations() async {
    await _delay();
    return stations.values.toList();
  }

  Future<EmergencyEvent> applyEmergencyAction(
    String emergencyId,
    EmergencyActionType action, {
    required AppUser operator,
    String? note,
  }) async {
    await _delay();
    final current = emergencies[emergencyId];
    if (current == null) {
      throw EmergencyWorkflowException('Emergency $emergencyId not found.');
    }
    final updated = EmergencyWorkflow.apply(
      current,
      action,
      operator: operator,
      at: clock(),
      note: note,
    );
    emergencies[emergencyId] = updated;
    onStoreChanged();
    emit(EmergencyChanged(updated));
    return updated;
  }

  // ------------------------------------------------------------- pipeline

  @protected
  void setLink(RealtimeLinkState state) {
    if (_linkState == state) return;
    _linkState = state;
    if (!_links.isClosed) _links.add(state);
  }

  @protected
  void emit(RealtimeEvent event) {
    if (!_events.isClosed) _events.add(event);
  }

  /// Store → update emergency records → publish. Unknown transmitters are
  /// registered on first contact so they appear in the fleet.
  @protected
  void ingest(Telemetry packet, {bool publish = true}) {
    vessels.putIfAbsent(
      packet.deviceId,
      () => Vessel(
        deviceId: packet.deviceId,
        name: packet.deviceId,
        registrationNumber: 'Unregistered',
        homePort: '—',
        ownerName: '—',
      ),
    );
    (history[packet.deviceId] ??= []).add(packet);
    final updated = _processor.process(
      packet,
      openEvent: openEmergencyFor(packet.deviceId),
      vesselName: vessels[packet.deviceId]?.name ?? packet.deviceId,
      newId: () => newEmergencyId(packet),
    );
    if (updated != null) emergencies[updated.id] = updated;
    onStoreChanged();
    if (publish) {
      emit(TelemetryReceived(packet));
      if (updated != null) emit(EmergencyChanged(updated));
    }
  }

  @protected
  EmergencyEvent? openEmergencyFor(String deviceId) {
    for (final e in emergencies.values) {
      if (e.deviceId == deviceId && e.isOpen) return e;
    }
    return null;
  }

  /// Id for a new emergency record.
  @protected
  String newEmergencyId(Telemetry packet) =>
      'EMG-${(++_emergencyCounter).toString().padLeft(4, '0')}';

  /// Called after any change to the stores (e.g. to persist them).
  @protected
  void onStoreChanged() {}
}
