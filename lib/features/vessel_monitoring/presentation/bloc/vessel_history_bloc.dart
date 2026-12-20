import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/utils/clock.dart';
import '../../../../shared/models/telemetry.dart';
import '../../domain/vessel_repository.dart';

class VesselHistoryRequested {
  const VesselHistoryRequested(this.window);
  final Duration window;
}

enum HistoryStatus { loading, success, failure }

class VesselHistoryState extends Equatable {
  const VesselHistoryState({
    this.status = HistoryStatus.loading,
    this.window = const Duration(days: 1),
    this.packets = const [],
    this.error,
  });

  final HistoryStatus status;
  final Duration window;

  /// Oldest first.
  final List<Telemetry> packets;
  final String? error;

  @override
  List<Object?> get props => [status, window, packets, error];
}

/// Telemetry track and log for one vessel.
class VesselHistoryBloc
    extends Bloc<VesselHistoryRequested, VesselHistoryState> {
  VesselHistoryBloc({
    required VesselRepository repository,
    required this.deviceId,
    Clock clock = systemClock,
  })  : _repository = repository,
        _clock = clock,
        super(const VesselHistoryState()) {
    on<VesselHistoryRequested>(_onRequested);
  }

  final VesselRepository _repository;
  final String deviceId;
  final Clock _clock;

  Future<void> _onRequested(
    VesselHistoryRequested event,
    Emitter<VesselHistoryState> emit,
  ) async {
    emit(VesselHistoryState(window: event.window, packets: state.packets));
    try {
      final now = _clock();
      final packets = await _repository.fetchHistory(
        deviceId,
        from: now.subtract(event.window),
        to: now,
      );
      emit(VesselHistoryState(
        status: HistoryStatus.success,
        window: event.window,
        packets: packets,
      ));
    } on Object catch (e) {
      emit(VesselHistoryState(
        status: HistoryStatus.failure,
        window: event.window,
        error: 'Could not load history. $e',
      ));
    }
  }
}
