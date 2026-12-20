import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../shared/models/activity_entry.dart';
import '../../../../shared/models/vessel_status.dart';
import '../../../../shared/repositories/fleet_monitor.dart';

sealed class DashboardEvent {
  const DashboardEvent();
}

class DashboardStarted extends DashboardEvent {
  const DashboardStarted();
}

class _SnapshotReceived extends DashboardEvent {
  const _SnapshotReceived(this.snapshot);
  final FleetSnapshot snapshot;
}

class FleetSummary extends Equatable {
  const FleetSummary({
    this.total = 0,
    this.normal = 0,
    this.stale = 0,
    this.offline = 0,
    this.emergency = 0,
  });

  factory FleetSummary.of(FleetSnapshot s) => FleetSummary(
        total: s.vessels.length,
        normal: s.count(VesselStatus.normal),
        stale: s.count(VesselStatus.stale),
        offline: s.count(VesselStatus.offline),
        emergency: s.count(VesselStatus.emergency),
      );

  final int total;

  /// Reporting within the expected interval.
  final int normal;
  final int stale;
  final int offline;
  final int emergency;

  @override
  List<Object> get props => [total, normal, stale, offline, emergency];
}

enum DashboardStatus { loading, ready }

class DashboardState extends Equatable {
  const DashboardState({
    this.status = DashboardStatus.loading,
    this.summary = const FleetSummary(),
    this.activities = const [],
  });

  final DashboardStatus status;
  final FleetSummary summary;
  final List<ActivityEntry> activities;

  @override
  List<Object> get props => [status, summary, activities];
}

/// Fleet statistics and the recent-activity feed.
class DashboardBloc extends Bloc<DashboardEvent, DashboardState> {
  DashboardBloc(this._monitor) : super(const DashboardState()) {
    on<DashboardStarted>(_onStarted);
    on<_SnapshotReceived>((e, emit) => emit(DashboardState(
          status: DashboardStatus.ready,
          summary: FleetSummary.of(e.snapshot),
          activities: e.snapshot.activities,
        )));
  }

  final FleetMonitor _monitor;
  StreamSubscription<FleetSnapshot>? _subscription;

  void _onStarted(DashboardStarted event, Emitter<DashboardState> emit) {
    _subscription ??=
        _monitor.snapshots.listen((s) => add(_SnapshotReceived(s)));
    final current = _monitor.current;
    if (current != null) add(_SnapshotReceived(current));
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}
