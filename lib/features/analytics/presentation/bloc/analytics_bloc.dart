import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/utils/clock.dart';
import '../../../../shared/models/telemetry.dart';
import '../../../../shared/models/vessel.dart';
import '../../../emergency/domain/emergency_repository.dart';
import '../../../settings/domain/app_settings.dart';
import '../../../vessel_monitoring/domain/vessel_repository.dart';
import '../../domain/analytics_report.dart';

class AnalyticsRequested {
  const AnalyticsRequested([this.filter]);

  /// `null` re-runs the current filter.
  final AnalyticsFilter? filter;
}

enum AnalyticsStatus { loading, success, failure }

class AnalyticsState extends Equatable {
  const AnalyticsState({
    required this.filter,
    this.status = AnalyticsStatus.loading,
    this.vessels = const [],
    this.report,
    this.error,
  });

  final AnalyticsFilter filter;
  final AnalyticsStatus status;
  final List<Vessel> vessels;
  final AnalyticsReport? report;
  final String? error;

  AnalyticsState copyWith({
    AnalyticsFilter? filter,
    AnalyticsStatus? status,
    List<Vessel>? vessels,
    AnalyticsReport? Function()? report,
    String? Function()? error,
  }) =>
      AnalyticsState(
        filter: filter ?? this.filter,
        status: status ?? this.status,
        vessels: vessels ?? this.vessels,
        report: report != null ? report() : this.report,
        error: error != null ? error() : this.error,
      );

  @override
  List<Object?> get props => [filter, status, vessels, report, error];
}

class AnalyticsBloc extends Bloc<AnalyticsRequested, AnalyticsState> {
  AnalyticsBloc({
    required VesselRepository vessels,
    required EmergencyRepository emergencies,
    required SettingsRepository settings,
    Clock clock = systemClock,
  })  : _vessels = vessels,
        _emergencies = emergencies,
        _settings = settings,
        super(AnalyticsState(
          filter: AnalyticsFilter(
            from: clock().subtract(const Duration(days: 7)),
            to: clock(),
          ),
        )) {
    on<AnalyticsRequested>(_onRequested);
  }

  final VesselRepository _vessels;
  final EmergencyRepository _emergencies;
  final SettingsRepository _settings;

  Future<void> _onRequested(
    AnalyticsRequested event,
    Emitter<AnalyticsState> emit,
  ) async {
    final filter = event.filter ?? state.filter;
    emit(state.copyWith(
      filter: filter,
      status: AnalyticsStatus.loading,
      error: () => null,
    ));
    try {
      final vessels = state.vessels.isNotEmpty
          ? state.vessels
          : (await _vessels.loadFleet()).map((r) => r.vessel).toList();
      final ids = filter.deviceId == null
          ? vessels.map((v) => v.deviceId).toList()
          : [filter.deviceId!];
      final histories = await Future.wait(ids.map(
          (id) => _vessels.fetchHistory(id, from: filter.from, to: filter.to)));
      final emergencies =
          await _emergencies.fetchEmergencies(since: filter.from);
      final report = AnalyticsCalculator.build(
        packetsByVessel: <String, List<Telemetry>>{
          for (var i = 0; i < ids.length; i++) ids[i]: histories[i],
        },
        emergencies: emergencies,
        filter: filter,
        expectedInterval: _settings.current.thresholds.expectedInterval,
      );
      emit(state.copyWith(
        status: AnalyticsStatus.success,
        vessels: vessels,
        report: () => report,
      ));
    } on Object catch (e) {
      emit(state.copyWith(
        status: AnalyticsStatus.failure,
        error: () => 'Could not build analytics. $e',
      ));
    }
  }
}
