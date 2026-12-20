import 'package:blue_horizon/core/utils/geo.dart';
import 'package:blue_horizon/features/marine_weather/domain/marine_conditions.dart';
import 'package:blue_horizon/features/vessel_monitoring/presentation/bloc/map_layers_cubit.dart';
import 'package:blue_horizon/features/vessel_monitoring/presentation/widgets/map/map_geojson.dart';
import 'package:blue_horizon/shared/models/vessel.dart';
import 'package:blue_horizon/shared/models/vessel_status.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fixtures.dart';

TrackedVessel _vessel(String id, VesselStatus status, {bool reported = true}) =>
    TrackedVessel(
      vessel: Vessel(
        deviceId: id,
        name: 'KM $id',
        registrationNumber: '-',
        homePort: '-',
        ownerName: '-',
      ),
      status: status,
      latest: reported ? packet(deviceId: id, lat: -8.5, lon: 111.8) : null,
    );

MarineConditions _conditions({
  double? windFrom = 270,
  double? waveFrom = 213,
  double? currentTowards = 90,
}) =>
    MarineConditions(
      requested: const GeoPoint(-8.5, 111.8),
      gridPoint: const GeoPoint(-8.5, 111.8),
      validAt: t0,
      fetchedAt: t0,
      source: 'test',
      windSpeed: const Measurement(12.3, 'kn'),
      windGust: const Measurement(15, 'kn'),
      windDirection: Bearing(windFrom, DirectionConvention.from),
      waveHeight: const Measurement(1.48, 'm'),
      wavePeriod: const Measurement(12, 's'),
      waveDirection: Bearing(waveFrom, DirectionConvention.from),
      currentVelocity: const Measurement.missing('kn'),
      currentDirection: Bearing(currentTowards, DirectionConvention.towards),
    );

List<Map<String, dynamic>> _features(Map<String, dynamic> fc) =>
    (fc['features'] as List).cast<Map<String, dynamic>>();

void main() {
  group('MapGeoJson.vessels', () {
    test('uses [lon, lat] order, status icons and omits unreported vessels',
        () {
      final fc = MapGeoJson.vessels([
        _vessel('A', VesselStatus.normal),
        _vessel('B', VesselStatus.offline, reported: false),
      ]);
      final f = _features(fc);
      expect(f, hasLength(1));
      expect(f.single['geometry']['coordinates'], [111.8, -8.5]);
      expect(f.single['properties']['icon'], 'vessel-normal');
      expect(f.single['id'], 'A');
    });

    test('draws selected and emergency vessels last (on top)', () {
      final f = _features(MapGeoJson.vessels([
        _vessel('SOS', VesselStatus.emergency),
        _vessel('SEL', VesselStatus.normal),
        _vessel('N', VesselStatus.normal),
      ], selectedId: 'SEL'));
      expect(f.map((e) => e['id']), ['N', 'SOS', 'SEL']);
      expect(f.last['properties']['icon'], 'vessel-normal-selected');
      expect(f[1]['properties']['icon'], 'vessel-emergency');
    });
  });

  group('MapGeoJson.weatherArrows', () {
    test('rotates arrows to the travel bearing, per convention', () {
      final f = _features(MapGeoJson.weatherArrows(
          [WeatherPoint(const GeoPoint(-8.5, 111.8), _conditions())]));
      final byKind = <String, Map<String, dynamic>>{
        for (final e in f)
          e['properties']['kind'] as String:
              e['properties'] as Map<String, dynamic>,
      };
      // Wind from 270° (W) travels towards 90° (E).
      expect(byKind['wind']!['rotation'], 90);
      // Waves from 213° travel towards 33°.
      expect(byKind['wave']!['rotation'], 33);
      // Currents are already "towards".
      expect(byKind['current']!['rotation'], 90);
      expect(byKind['wind']!['label'], '12.3 kn');
      // Direction known but speed missing: arrow without a made-up value.
      expect(byKind['current']!['label'], '');
    });

    test('creates no arrow when the direction is unavailable', () {
      final f = _features(MapGeoJson.weatherArrows([
        WeatherPoint(
          const GeoPoint(-8.5, 111.8),
          _conditions(windFrom: null, currentTowards: null),
        ),
      ]));
      expect(f.map((e) => e['properties']['kind']), ['wave']);
    });
  });

  test('radius polygon is closed and every vertex is on the circle', () {
    const center = GeoPoint(-8.5, 111.8);
    final f = _features(MapGeoJson.radius(center, 10, emergency: true));
    final ring = (f.single['geometry']['coordinates'] as List).single as List;
    expect(ring.first, ring.last);
    for (final c in ring.cast<List<double>>()) {
      expect(Geo.distanceKm(center, GeoPoint(c[1], c[0])), closeTo(10, 0.01));
    }
    expect(f.single['properties']['emergency'], isTrue);
  });

  test('a track needs at least two points', () {
    expect(_features(MapGeoJson.track(const [GeoPoint(0, 0)])), isEmpty);
    expect(
      _features(MapGeoJson.track(const [GeoPoint(0, 0), GeoPoint(1, 1)]))
          .single['geometry']['type'],
      'LineString',
    );
  });

  test('MapLayersCubit toggles layers and clamps opacity', () {
    final cubit = MapLayersCubit();
    expect(cubit.state.bathymetry, isFalse);
    cubit
      ..toggleBathymetry(true)
      ..setBathymetryOpacity(5)
      ..toggleWind(false);
    expect(cubit.state.bathymetry, isTrue);
    expect(cubit.state.bathymetryOpacity, 1.0);
    expect(cubit.state.wind, isFalse);
    expect(cubit.state.anyWeather, isTrue);
  });
}
