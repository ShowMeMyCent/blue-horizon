import '../../../../../core/utils/formatters.dart';
import '../../../../../core/utils/geo.dart';
import '../../../../../shared/models/vessel.dart';
import '../../../../../shared/models/vessel_status.dart';
import '../../../../marine_weather/domain/marine_conditions.dart';

/// A forecast to draw at a map position.
class WeatherPoint {
  const WeatherPoint(this.position, this.conditions);

  final GeoPoint position;
  final MarineConditions conditions;
}

/// Pure builders turning domain models into GeoJSON for MapLibre sources.
/// Kept free of map types so they can be unit-tested.
abstract final class MapGeoJson {
  static const empty = <String, dynamic>{
    'type': 'FeatureCollection',
    'features': <Map<String, dynamic>>[],
  };

  static Map<String, dynamic> _collection(List<Map<String, dynamic>> f) =>
      {'type': 'FeatureCollection', 'features': f};

  static List<double> _coord(GeoPoint p) => [p.longitude, p.latitude];

  static String vesselIcon(VesselStatus status, {required bool selected}) =>
      'vessel-${status.name}${selected ? '-selected' : ''}';

  /// One point per vessel with a known position. Vessels that never
  /// reported are omitted rather than placed at a made-up location.
  /// Features are ordered by `sort` because later symbols draw on top.
  static Map<String, dynamic> vessels(
    Iterable<TrackedVessel> vessels, {
    String? selectedId,
  }) =>
      _collection(_vesselFeatures(vessels, selectedId)
        ..sort((a, b) => (a['properties']['sort'] as int)
            .compareTo(b['properties']['sort'] as int)));

  static List<Map<String, dynamic>> _vesselFeatures(
    Iterable<TrackedVessel> vessels,
    String? selectedId,
  ) =>
      [
        for (final v in vessels)
          if (v.position != null)
            {
              'type': 'Feature',
              'id': v.id,
              'geometry': {'type': 'Point', 'coordinates': _coord(v.position!)},
              'properties': {
                'id': v.id,
                'label': v.name,
                'status': v.status.name,
                'selected': v.id == selectedId,
                'icon': vesselIcon(v.status, selected: v.id == selectedId),
                // Draw order: selected > emergency > others.
                'sort': v.id == selectedId
                    ? 3
                    : v.status == VesselStatus.emergency
                        ? 2
                        : 1,
              },
            },
      ];

  /// Geodesic circle approximated by [steps] vertices.
  static Map<String, dynamic> radius(
    GeoPoint center,
    double radiusKm, {
    bool emergency = false,
    int steps = 72,
  }) {
    final ring = [
      for (var i = 0; i <= steps; i++)
        _coord(Geo.destination(center, 360.0 * i / steps, radiusKm)),
    ];
    return _collection([
      {
        'type': 'Feature',
        'geometry': {
          'type': 'Polygon',
          'coordinates': [ring],
        },
        'properties': {'emergency': emergency},
      },
    ]);
  }

  static Map<String, dynamic> track(List<GeoPoint> points) => points.length < 2
      ? empty
      : _collection([
          {
            'type': 'Feature',
            'geometry': {
              'type': 'LineString',
              'coordinates': points.map(_coord).toList(),
            },
            'properties': <String, dynamic>{},
          },
        ]);

  static Map<String, dynamic> point(GeoPoint? p) => p == null
      ? empty
      : _collection([
          {
            'type': 'Feature',
            'geometry': {'type': 'Point', 'coordinates': _coord(p)},
            'properties': <String, dynamic>{},
          },
        ]);

  /// One arrow feature per available flow (wind, wave, current) per point.
  /// `rotation` is the *travel* bearing (clockwise from true north), so an
  /// icon drawn pointing north and rotated with map alignment points where
  /// the flow goes. Missing directions produce no feature — never a guess.
  static Map<String, dynamic> weatherArrows(List<WeatherPoint> points) {
    final features = <Map<String, dynamic>>[];
    for (final (i, wp) in points.indexed) {
      final c = wp.conditions;
      void add(String kind, Bearing bearing, Measurement magnitude) {
        final travel = bearing.travelDegrees;
        if (travel == null) return;
        features.add({
          'type': 'Feature',
          'id': '$kind-$i',
          'geometry': {'type': 'Point', 'coordinates': _coord(wp.position)},
          'properties': {
            'kind': kind,
            'rotation': travel,
            'label': magnitude.isAvailable
                ? '${Formatters.number(magnitude.value)} ${magnitude.unit}'
                : '',
          },
        });
      }

      add('wind', c.windDirection, c.windSpeed);
      add('wave', c.waveDirection, c.waveHeight);
      add('current', c.currentDirection, c.currentVelocity);
    }
    return _collection(features);
  }
}
