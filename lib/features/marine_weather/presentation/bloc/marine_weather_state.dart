part of 'marine_weather_bloc.dart';

enum WeatherStatus { idle, loading, success, failure }

class MarineWeatherState extends Equatable {
  const MarineWeatherState({
    required this.radiusKm,
    required this.nearbyEnabled,
    required this.source,
    this.status = WeatherStatus.idle,
    this.targetId,
    this.target,
    this.conditions,
    this.samples = const [],
    this.samplesLoading = false,
    this.lastSuccessfulUpdate,
    this.error,
  });

  final double radiusKm;
  final bool nearbyEnabled;
  final String source;
  final WeatherStatus status;
  final String? targetId;
  final GeoPoint? target;

  /// Last good conditions for [target]; kept while a refresh fails.
  final MarineConditions? conditions;
  final List<MarineConditions> samples;
  final bool samplesLoading;
  final DateTime? lastSuccessfulUpdate;
  final String? error;

  MarineWeatherState cleared() => MarineWeatherState(
        radiusKm: radiusKm,
        nearbyEnabled: nearbyEnabled,
        source: source,
        lastSuccessfulUpdate: lastSuccessfulUpdate,
      );

  MarineWeatherState copyWith({
    double? radiusKm,
    bool? nearbyEnabled,
    WeatherStatus? status,
    String? Function()? targetId,
    GeoPoint? Function()? target,
    MarineConditions? Function()? conditions,
    List<MarineConditions>? samples,
    bool? samplesLoading,
    DateTime? Function()? lastSuccessfulUpdate,
    String? Function()? error,
  }) =>
      MarineWeatherState(
        radiusKm: radiusKm ?? this.radiusKm,
        nearbyEnabled: nearbyEnabled ?? this.nearbyEnabled,
        source: source,
        status: status ?? this.status,
        targetId: targetId != null ? targetId() : this.targetId,
        target: target != null ? target() : this.target,
        conditions: conditions != null ? conditions() : this.conditions,
        samples: samples ?? this.samples,
        samplesLoading: samplesLoading ?? this.samplesLoading,
        lastSuccessfulUpdate: lastSuccessfulUpdate != null
            ? lastSuccessfulUpdate()
            : this.lastSuccessfulUpdate,
        error: error != null ? error() : this.error,
      );

  @override
  List<Object?> get props => [
        radiusKm,
        nearbyEnabled,
        source,
        status,
        targetId,
        target,
        conditions,
        samples,
        samplesLoading,
        lastSuccessfulUpdate,
        error,
      ];
}
