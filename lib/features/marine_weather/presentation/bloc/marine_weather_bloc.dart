import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/geo.dart';
import '../../domain/marine_conditions.dart';

part 'marine_weather_event.dart';
part 'marine_weather_state.dart';

/// Forecast around a target position (usually the selected vessel), the
/// search-radius setting and optional sample points on the radius circle.
///
/// Weather failures never block the map: the state carries the error and
/// the last good data separately.
class MarineWeatherBloc extends Bloc<MarineWeatherEvent, MarineWeatherState> {
  MarineWeatherBloc({
    required MarineWeatherRepository repository,
    double initialRadiusKm = AppConstants.defaultSearchRadiusKm,
    bool nearbySamples = true,
  })  : _repository = repository,
        super(MarineWeatherState(
          radiusKm: initialRadiusKm,
          nearbyEnabled: nearbySamples,
          source: repository.sourceName,
        )) {
    on<MarineWeatherTargetChanged>(_onTarget);
    on<MarineWeatherRadiusChanged>(_onRadius);
    on<MarineWeatherNearbyToggled>(_onNearbyToggled);
    on<MarineWeatherRefreshRequested>(_onRefresh);
    on<MarineWeatherCleared>((e, emit) => emit(state.cleared()));
  }

  final MarineWeatherRepository _repository;

  /// Positions closer than this to the current target reuse its data.
  static const _retargetThresholdKm = 1.0;

  Future<void> _onTarget(
    MarineWeatherTargetChanged event,
    Emitter<MarineWeatherState> emit,
  ) async {
    final previous = state.target;
    final sameTarget = previous != null &&
        state.targetId == event.targetId &&
        Geo.distanceKm(previous, event.position) < _retargetThresholdKm &&
        state.status == WeatherStatus.success;
    if (sameTarget) return;
    emit(state.copyWith(
      targetId: () => event.targetId,
      target: () => event.position,
      conditions: state.targetId == event.targetId ? null : () => null,
      samples: state.targetId == event.targetId ? null : const [],
    ));
    await _load(emit);
  }

  Future<void> _onRadius(
    MarineWeatherRadiusChanged event,
    Emitter<MarineWeatherState> emit,
  ) async {
    final km = event.radiusKm.clamp(
      AppConstants.minSearchRadiusKm,
      AppConstants.maxSearchRadiusKm,
    );
    emit(state.copyWith(radiusKm: km, samples: const []));
    await _loadSamples(emit);
  }

  Future<void> _onNearbyToggled(
    MarineWeatherNearbyToggled event,
    Emitter<MarineWeatherState> emit,
  ) async {
    emit(state.copyWith(nearbyEnabled: event.enabled, samples: const []));
    await _loadSamples(emit);
  }

  Future<void> _onRefresh(
    MarineWeatherRefreshRequested event,
    Emitter<MarineWeatherState> emit,
  ) =>
      _load(emit, force: true);

  Future<void> _load(
    Emitter<MarineWeatherState> emit, {
    bool force = false,
  }) async {
    final target = state.target;
    if (target == null) return;
    emit(state.copyWith(status: WeatherStatus.loading, error: () => null));
    try {
      final conditions =
          await _repository.conditionsAt(target, forceRefresh: force);
      // The operator may have selected another vessel meanwhile.
      if (state.target != target) return;
      emit(state.copyWith(
        status: WeatherStatus.success,
        conditions: () => conditions,
        lastSuccessfulUpdate: () => conditions.fetchedAt,
      ));
    } on Object catch (e) {
      if (state.target != target) return;
      emit(state.copyWith(
        status: WeatherStatus.failure,
        error: () => e is MarineWeatherException
            ? e.message
            : 'Marine weather unavailable.',
      ));
    }
    await _loadSamples(emit);
  }

  Future<void> _loadSamples(Emitter<MarineWeatherState> emit) async {
    final target = state.target;
    final radius = state.radiusKm;
    if (target == null || !state.nearbyEnabled) return;
    emit(state.copyWith(samplesLoading: true));
    try {
      final samples = await _repository.samplesAround(target, radius);
      if (state.target != target || state.radiusKm != radius) return;
      emit(state.copyWith(samples: samples, samplesLoading: false));
    } on Object {
      if (state.target != target) return;
      // Samples are supplementary; the main panel already reports errors.
      emit(state.copyWith(samples: const [], samplesLoading: false));
    }
  }
}
