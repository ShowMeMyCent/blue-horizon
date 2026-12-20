import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../shared/models/vessel.dart';
import '../../../../shared/models/vessel_status.dart';
import '../../../../shared/repositories/fleet_monitor.dart';

part 'vessel_event.dart';
part 'vessel_state.dart';

/// Vessel list, positions, live status and the operator's selection.
class VesselBloc extends Bloc<VesselEvent, VesselState> {
  VesselBloc(this._monitor) : super(const VesselState()) {
    on<VesselMonitoringStarted>(_onStarted);
    on<_FleetSnapshotReceived>(_onSnapshot);
    on<VesselSelected>(
        (e, emit) => emit(state.copyWith(selectedId: () => e.deviceId)));
    on<VesselSearchChanged>((e, emit) => emit(state.copyWith(query: e.query)));
    on<VesselStatusFilterChanged>(
        (e, emit) => emit(state.copyWith(statusFilter: () => e.status)));
  }

  final FleetMonitor _monitor;
  StreamSubscription<FleetSnapshot>? _subscription;

  Future<void> _onStarted(
    VesselMonitoringStarted event,
    Emitter<VesselState> emit,
  ) async {
    emit(state.copyWith(
        loadStatus: VesselLoadStatus.loading, error: () => null));
    _subscription ??=
        _monitor.snapshots.listen((s) => add(_FleetSnapshotReceived(s)));
    try {
      await _monitor.start();
    } on Object catch (e) {
      emit(state.copyWith(
        loadStatus: VesselLoadStatus.failure,
        error: () => 'Could not load vessels. $e',
      ));
    }
  }

  void _onSnapshot(_FleetSnapshotReceived event, Emitter<VesselState> emit) {
    emit(state.copyWith(
      loadStatus: VesselLoadStatus.ready,
      vessels: event.snapshot.vessels,
      evaluatedAt: event.snapshot.evaluatedAt,
      error: () => null,
    ));
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}
