import 'package:equatable/equatable.dart';

import '../../../core/utils/geo.dart';

/// How a bearing should be read.
enum DirectionConvention {
  /// Meteorological convention (wind, waves): direction the flow comes FROM.
  from,

  /// Oceanographic convention (currents): direction the flow goes TOWARDS.
  towards,
}

/// A scalar value with its unit. `value == null` means the provider did not
/// return the variable for this location/time.
class Measurement extends Equatable {
  const Measurement(this.value, this.unit);

  const Measurement.missing(this.unit) : value = null;

  final double? value;
  final String unit;

  bool get isAvailable => value != null;

  @override
  List<Object?> get props => [value, unit];
}

/// A bearing in degrees clockwise from true north (0–360) plus its
/// convention. Direction is never expressed as a speed.
class Bearing extends Equatable {
  const Bearing(this.degrees, this.convention);

  final double? degrees;
  final DirectionConvention convention;

  bool get isAvailable => degrees != null;

  /// Direction the flow is travelling — what an arrow should point at.
  double? get travelDegrees {
    final d = degrees;
    if (d == null) return null;
    return convention == DirectionConvention.from
        ? Geo.normalizeBearing(d + 180)
        : Geo.normalizeBearing(d);
  }

  @override
  List<Object?> get props => [degrees, convention];
}

class HourlyMarinePoint extends Equatable {
  const HourlyMarinePoint({
    required this.time,
    this.waveHeight,
    this.windSpeed,
  });

  final DateTime time;
  final double? waveHeight;
  final double? windSpeed;

  @override
  List<Object?> get props => [time, waveHeight, windSpeed];
}

/// Forecast/model conditions for one coordinate. These are NOT onboard
/// sensor measurements.
class MarineConditions extends Equatable {
  const MarineConditions({
    required this.requested,
    required this.gridPoint,
    required this.validAt,
    required this.fetchedAt,
    required this.source,
    required this.windSpeed,
    required this.windGust,
    required this.windDirection,
    required this.waveHeight,
    required this.wavePeriod,
    required this.waveDirection,
    required this.currentVelocity,
    required this.currentDirection,
    this.hourly = const [],
  });

  /// Coordinate that was asked for.
  final GeoPoint requested;

  /// Centre of the model grid cell the provider actually used.
  final GeoPoint gridPoint;

  /// Model time step the values are valid for (UTC).
  final DateTime validAt;
  final DateTime fetchedAt;
  final String source;

  final Measurement windSpeed;
  final Measurement windGust;
  final Bearing windDirection;
  final Measurement waveHeight;
  final Measurement wavePeriod;
  final Bearing waveDirection;
  final Measurement currentVelocity;
  final Bearing currentDirection;

  final List<HourlyMarinePoint> hourly;

  bool get hasAnyData => [
        windSpeed.isAvailable,
        waveHeight.isAvailable,
        currentVelocity.isAvailable,
        windDirection.isAvailable,
        waveDirection.isAvailable,
        currentDirection.isAvailable,
      ].any((x) => x);

  @override
  List<Object?> get props => [
        requested,
        gridPoint,
        validAt,
        fetchedAt,
        source,
        windSpeed,
        windGust,
        windDirection,
        waveHeight,
        wavePeriod,
        waveDirection,
        currentVelocity,
        currentDirection,
        hourly,
      ];
}

class MarineWeatherException implements Exception {
  const MarineWeatherException(this.message);
  final String message;

  @override
  String toString() => message;
}

abstract class MarineWeatherRepository {
  /// Conditions at [point]. Served from cache when fresh.
  Future<MarineConditions> conditionsAt(GeoPoint point, {bool forceRefresh});

  /// Forecast points on the circle of [radiusKm] around [center] (N, E, S, W)
  /// — individual model points for context, not an areal measurement.
  Future<List<MarineConditions>> samplesAround(
    GeoPoint center,
    double radiusKm,
  );

  String get sourceName;
}
