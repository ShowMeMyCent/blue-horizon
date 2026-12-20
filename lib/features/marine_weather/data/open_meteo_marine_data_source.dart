import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../core/utils/clock.dart';
import '../../../core/utils/geo.dart';
import '../../../core/utils/units.dart';
import '../domain/marine_conditions.dart';
import 'marine_weather_data_source.dart';

/// Open-Meteo Marine API (waves, ocean currents) combined with the Open-Meteo
/// Forecast API (10 m wind), which the marine endpoint does not provide.
///
/// Conventions (per Open-Meteo docs): wind and wave directions are the
/// direction the flow comes FROM; ocean current direction is the direction
/// the current flows TOWARDS.
class OpenMeteoMarineDataSource implements MarineWeatherDataSource {
  OpenMeteoMarineDataSource({
    required Dio dio,
    required this.marineUrl,
    required this.forecastUrl,
    Clock clock = systemClock,
  })  : _dio = dio,
        _clock = clock;

  final Dio _dio;
  final String marineUrl;
  final String forecastUrl;
  final Clock _clock;

  static const _marineCurrent = 'wave_height,wave_direction,wave_period,'
      'ocean_current_velocity,ocean_current_direction';
  static const _windCurrent =
      'wind_speed_10m,wind_direction_10m,wind_gusts_10m';

  @override
  String get name => 'Open-Meteo (marine & weather models)';

  @override
  Future<List<MarineConditions>> fetch(List<GeoPoint> points) async {
    if (points.isEmpty) return const [];
    final common = {
      'latitude': points.map((p) => p.latitude.toStringAsFixed(4)).join(','),
      'longitude': points.map((p) => p.longitude.toStringAsFixed(4)).join(','),
      'forecast_days': 2,
      'timezone': 'GMT',
      // Prefer the nearest sea grid cell for coastal positions.
      'cell_selection': 'sea',
    };
    final responses = await Future.wait([
      _request(marineUrl, {
        ...common,
        'current': _marineCurrent,
        'hourly': 'wave_height',
      }),
      _request(forecastUrl, {
        ...common,
        'current': _windCurrent,
        'hourly': 'wind_speed_10m',
        'wind_speed_unit': 'kn',
      }),
    ]);
    final marine = responses[0];
    final wind = responses[1];
    if (marine == null && wind == null) {
      throw const MarineWeatherException(
        'Marine weather service is unavailable. Try again later.',
      );
    }
    final fetchedAt = _clock();
    return [
      for (var i = 0; i < points.length; i++)
        _parse(
          points[i],
          marine == null ? null : _at(marine, i),
          wind == null ? null : _at(wind, i),
          fetchedAt,
        ),
    ];
  }

  Future<Object?> _request(String url, Map<String, Object> query) async {
    try {
      final res = await _dio.get<Object>(url, queryParameters: query);
      return res.data;
    } on DioException catch (e) {
      debugPrint('Open-Meteo request failed ($url): ${e.message}');
      return null;
    }
  }

  /// Single-location responses are an object, multi-location ones a list.
  static Map<String, dynamic>? _at(Object body, int index) {
    if (body is List) {
      return index < body.length ? body[index] as Map<String, dynamic> : null;
    }
    return index == 0 ? body as Map<String, dynamic> : null;
  }

  MarineConditions _parse(
    GeoPoint requested,
    Map<String, dynamic>? marine,
    Map<String, dynamic>? wind,
    DateTime fetchedAt,
  ) {
    final m = _Block(marine);
    final w = _Block(wind);
    final validAt = m.time ?? w.time ?? fetchedAt;
    final grid = marine ?? wind;

    return MarineConditions(
      requested: requested,
      gridPoint: grid == null
          ? requested
          : GeoPoint(
              (grid['latitude'] as num).toDouble(),
              (grid['longitude'] as num).toDouble(),
            ),
      validAt: validAt,
      fetchedAt: fetchedAt,
      source: name,
      windSpeed: w.speed('wind_speed_10m'),
      windGust: w.speed('wind_gusts_10m'),
      windDirection:
          Bearing(w.value('wind_direction_10m'), DirectionConvention.from),
      waveHeight: m.measurement('wave_height'),
      wavePeriod: m.measurement('wave_period'),
      waveDirection:
          Bearing(m.value('wave_direction'), DirectionConvention.from),
      currentVelocity: m.speed('ocean_current_velocity'),
      currentDirection: Bearing(
        m.value('ocean_current_direction'),
        DirectionConvention.towards,
      ),
      hourly: _hourly(marine, wind, validAt),
    );
  }

  List<HourlyMarinePoint> _hourly(
    Map<String, dynamic>? marine,
    Map<String, dynamic>? wind,
    DateTime from,
  ) {
    final points = <String, ({double? wave, double? wind})>{};
    void collect(Map<String, dynamic>? body, String key, bool isWave) {
      final hourly = body?['hourly'];
      if (hourly is! Map<String, dynamic>) return;
      final times = hourly['time'] as List<dynamic>? ?? const [];
      final values = hourly[key] as List<dynamic>? ?? const [];
      for (var i = 0; i < times.length && i < values.length; i++) {
        final t = times[i] as String;
        final v = (values[i] as num?)?.toDouble();
        final prev = points[t] ?? (wave: null, wind: null);
        points[t] =
            isWave ? (wave: v, wind: prev.wind) : (wave: prev.wave, wind: v);
      }
    }

    collect(marine, 'wave_height', true);
    collect(wind, 'wind_speed_10m', false);
    final start = from.subtract(const Duration(hours: 1));
    final end = from.add(const Duration(hours: 24));
    final list = points.entries
        .map((e) => HourlyMarinePoint(
              time: _Block.parseTime(e.key),
              waveHeight: e.value.wave,
              windSpeed: e.value.wind,
            ))
        .where((p) => p.time.isAfter(start) && p.time.isBefore(end))
        .toList()
      ..sort((a, b) => a.time.compareTo(b.time));
    return list;
  }
}

/// Reads the `current` / `current_units` block of one response.
class _Block {
  _Block(Map<String, dynamic>? body)
      : current = body?['current'] as Map<String, dynamic>?,
        units = body?['current_units'] as Map<String, dynamic>?;

  final Map<String, dynamic>? current;
  final Map<String, dynamic>? units;

  static DateTime parseTime(String raw) => DateTime.parse('${raw}Z');

  DateTime? get time {
    final raw = current?['time'];
    return raw is String ? parseTime(raw) : null;
  }

  double? value(String key) => (current?[key] as num?)?.toDouble();

  String unit(String key) => units?[key] as String? ?? '';

  Measurement measurement(String key) => Measurement(value(key), unit(key));

  /// Speeds are normalised to knots; unknown units are kept as reported.
  Measurement speed(String key) {
    final v = value(key);
    final u = unit(key);
    if (v == null) return const Measurement.missing(Units.knots);
    final knots = Units.toKnots(v, u);
    return knots == null ? Measurement(v, u) : Measurement(knots, Units.knots);
  }
}
