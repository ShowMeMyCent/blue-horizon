part of 'marine_weather_bloc.dart';

sealed class MarineWeatherEvent {
  const MarineWeatherEvent();
}

class MarineWeatherTargetChanged extends MarineWeatherEvent {
  const MarineWeatherTargetChanged({
    required this.targetId,
    required this.position,
  });

  /// Identifies what the position belongs to (e.g. a device id).
  final String targetId;
  final GeoPoint position;
}

class MarineWeatherRadiusChanged extends MarineWeatherEvent {
  const MarineWeatherRadiusChanged(this.radiusKm);
  final double radiusKm;
}

class MarineWeatherNearbyToggled extends MarineWeatherEvent {
  const MarineWeatherNearbyToggled(this.enabled);
  final bool enabled;
}

class MarineWeatherRefreshRequested extends MarineWeatherEvent {
  const MarineWeatherRefreshRequested();
}

class MarineWeatherCleared extends MarineWeatherEvent {
  const MarineWeatherCleared();
}
