import 'dart:convert';

import 'package:maplibre_gl/maplibre_gl.dart';

import '../map_geojson.dart';

/// A GeoJSON source that only pushes data to the map when it changed, so a
/// telemetry update for one vessel does not re-upload unchanged layers.
class GeoJsonSource {
  GeoJsonSource(this.id);

  final String id;
  String? _last;

  Future<void> add(MapLibreMapController c) async {
    _last = jsonEncode(MapGeoJson.empty);
    await c.addGeoJsonSource(id, MapGeoJson.empty, promoteId: 'id');
  }

  Future<void> set(MapLibreMapController c, Map<String, dynamic> data) async {
    final encoded = jsonEncode(data);
    if (encoded == _last) return;
    _last = encoded;
    await c.setGeoJsonSource(id, data);
  }
}
