import 'package:blue_horizon/core/utils/geo.dart';
import 'package:blue_horizon/features/marine_weather/data/marine_weather_data_source.dart';
import 'package:blue_horizon/features/marine_weather/data/marine_weather_repository_impl.dart';
import 'package:blue_horizon/features/marine_weather/data/open_meteo_marine_data_source.dart';
import 'package:blue_horizon/features/marine_weather/domain/marine_conditions.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockDio extends Mock implements Dio {}

const _marineUrl = 'https://marine.test/v1/marine';
const _forecastUrl = 'https://forecast.test/v1/forecast';

/// Shapes copied from real Open-Meteo responses.
Map<String, dynamic> _marine({double? currentVelocity = 3.6}) => {
      'latitude': -8.541664,
      'longitude': 111.70836,
      'current_units': {
        'time': 'iso8601',
        'wave_height': 'm',
        'wave_direction': '°',
        'wave_period': 's',
        'ocean_current_velocity': 'km/h',
        'ocean_current_direction': '°',
      },
      'current': {
        'time': '2026-12-14T02:30',
        'wave_height': 1.48,
        'wave_direction': 213,
        'wave_period': 12.3,
        'ocean_current_velocity': currentVelocity,
        'ocean_current_direction': 90,
      },
      'hourly': {
        'time': ['2026-12-14T02:00', '2026-12-14T03:00'],
        'wave_height': [1.48, 1.46],
      },
    };

final _wind = {
  'latitude': -8.5413,
  'longitude': 111.74549,
  'current_units': {
    'wind_speed_10m': 'kn',
    'wind_direction_10m': '°',
    'wind_gusts_10m': 'kn',
  },
  'current': {
    'time': '2026-12-14T02:30',
    'wind_speed_10m': 1.6,
    'wind_direction_10m': 270,
    'wind_gusts_10m': 3.5,
  },
};

Response<Object> _ok(Object body) =>
    Response(requestOptions: RequestOptions(), data: body, statusCode: 200);

void main() {
  group('OpenMeteoMarineDataSource', () {
    late _MockDio dio;
    late OpenMeteoMarineDataSource source;

    setUp(() {
      dio = _MockDio();
      source = OpenMeteoMarineDataSource(
        dio: dio,
        marineUrl: _marineUrl,
        forecastUrl: _forecastUrl,
        clock: () => DateTime.utc(2026, 12, 14, 2, 40),
      );
    });

    void answer(String url, Object Function() body) =>
        when(() => dio.get<Object>(
              url,
              queryParameters: any(named: 'queryParameters'),
            )).thenAnswer((_) async => _ok(body()));

    test('parses all variables, units and direction conventions', () async {
      answer(_marineUrl, () => _marine());
      answer(_forecastUrl, () => _wind);
      final c = (await source.fetch([const GeoPoint(-8.55, 111.75)])).single;

      expect(c.validAt, DateTime.utc(2026, 12, 14, 2, 30));
      expect(c.waveHeight, const Measurement(1.48, 'm'));
      expect(c.wavePeriod, const Measurement(12.3, 's'));
      expect(c.windSpeed, const Measurement(1.6, 'kn'));
      expect(c.windGust, const Measurement(3.5, 'kn'));
      // 3.6 km/h → 1.94 kn
      expect(c.currentVelocity.unit, 'kn');
      expect(c.currentVelocity.value, closeTo(1.944, 0.001));

      // Wind/waves come FROM a bearing; arrows point the opposite way.
      expect(c.windDirection.convention, DirectionConvention.from);
      expect(c.windDirection.travelDegrees, 90);
      expect(c.waveDirection.travelDegrees, 33);
      // Currents flow TOWARDS their bearing.
      expect(c.currentDirection.convention, DirectionConvention.towards);
      expect(c.currentDirection.travelDegrees, 90);
      expect(c.hourly, hasLength(2));
    });

    test('reports missing variables instead of inventing them', () async {
      answer(_marineUrl, () => _marine(currentVelocity: null));
      when(() => dio.get<Object>(_forecastUrl,
              queryParameters: any(named: 'queryParameters')))
          .thenThrow(DioException(requestOptions: RequestOptions()));
      final c = (await source.fetch([const GeoPoint(-8.55, 111.75)])).single;
      expect(c.currentVelocity.isAvailable, isFalse);
      expect(c.windSpeed.isAvailable, isFalse);
      expect(c.windDirection.isAvailable, isFalse);
      expect(c.waveHeight.isAvailable, isTrue);
    });

    test('throws when both providers fail', () async {
      when(() => dio.get<Object>(any(),
              queryParameters: any(named: 'queryParameters')))
          .thenThrow(DioException(requestOptions: RequestOptions()));
      expect(
        source.fetch([const GeoPoint(-8.55, 111.75)]),
        throwsA(isA<MarineWeatherException>()),
      );
    });

    test('maps multi-location array responses by index', () async {
      answer(_marineUrl, () => [_marine(), _marine(currentVelocity: 0)]);
      answer(_forecastUrl, () => [_wind, _wind]);
      final list = await source.fetch(const [
        GeoPoint(-8.5, 111.7),
        GeoPoint(-8.6, 111.8),
      ]);
      expect(list, hasLength(2));
      expect(list[1].currentVelocity.value, 0);
    });
  });

  group('MarineWeatherRepositoryImpl', () {
    late _CountingSource source;
    late DateTime now;
    late MarineWeatherRepositoryImpl repo;

    setUp(() {
      source = _CountingSource();
      now = DateTime.utc(2026, 12, 14, 8);
      repo = MarineWeatherRepositoryImpl(
        dataSource: source,
        ttl: const Duration(minutes: 30),
        clock: () => now,
      );
      source.clock = () => now;
    });

    test('serves nearby points from cache within the TTL', () async {
      await repo.conditionsAt(const GeoPoint(-8.5, 111.8));
      await repo.conditionsAt(const GeoPoint(-8.501, 111.801));
      expect(source.calls, 1);
      now = now.add(const Duration(minutes: 31));
      await repo.conditionsAt(const GeoPoint(-8.5, 111.8));
      expect(source.calls, 2);
    });

    test('coalesces concurrent requests for the same cell', () async {
      await Future.wait([
        repo.conditionsAt(const GeoPoint(-8.5, 111.8)),
        repo.conditionsAt(const GeoPoint(-8.5, 111.8)),
      ]);
      expect(source.calls, 1);
    });

    test('samples four points on the circle in one request', () async {
      final samples = await repo.samplesAround(const GeoPoint(-8.5, 111.8), 10);
      expect(samples, hasLength(4));
      expect(source.calls, 1);
      expect(source.lastBatch, 4);
      final north = source.lastPoints.first;
      expect(Geo.distanceKm(const GeoPoint(-8.5, 111.8), north),
          closeTo(10, 0.01));
      expect(north.latitude, greaterThan(-8.5));
    });
  });
}

class _CountingSource implements MarineWeatherDataSource {
  int calls = 0;
  int lastBatch = 0;
  List<GeoPoint> lastPoints = const [];
  DateTime Function() clock = DateTime.now;

  @override
  String get name => 'test';

  @override
  Future<List<MarineConditions>> fetch(List<GeoPoint> points) async {
    calls++;
    lastBatch = points.length;
    lastPoints = points;
    return [
      for (final p in points)
        MarineConditions(
          requested: p,
          gridPoint: p,
          validAt: clock(),
          fetchedAt: clock(),
          source: name,
          windSpeed: const Measurement(5, 'kn'),
          windGust: const Measurement(7, 'kn'),
          windDirection: const Bearing(90, DirectionConvention.from),
          waveHeight: const Measurement(1, 'm'),
          wavePeriod: const Measurement(8, 's'),
          waveDirection: const Bearing(180, DirectionConvention.from),
          currentVelocity: const Measurement(0.3, 'kn'),
          currentDirection: const Bearing(45, DirectionConvention.towards),
        ),
    ];
  }
}
