import 'dart:math' as math;

import 'package:equatable/equatable.dart';

/// Platform-neutral coordinate used by the domain layer (the map layer
/// converts to `LatLng`).
class GeoPoint extends Equatable {
  const GeoPoint(this.latitude, this.longitude);

  final double latitude;
  final double longitude;

  @override
  List<Object> get props => [latitude, longitude];
}

abstract final class Geo {
  static const earthRadiusKm = 6371.0088;

  static double _rad(double deg) => deg * math.pi / 180;
  static double _deg(double rad) => rad * 180 / math.pi;

  /// Great-circle distance in kilometres.
  static double distanceKm(GeoPoint a, GeoPoint b) {
    final dLat = _rad(b.latitude - a.latitude);
    final dLon = _rad(b.longitude - a.longitude);
    final h = math.pow(math.sin(dLat / 2), 2) +
        math.cos(_rad(a.latitude)) *
            math.cos(_rad(b.latitude)) *
            math.pow(math.sin(dLon / 2), 2);
    return 2 * earthRadiusKm * math.asin(math.min(1, math.sqrt(h)));
  }

  /// Point reached travelling [distanceKm] from [origin] on [bearingDeg]
  /// (degrees clockwise from true north).
  static GeoPoint destination(
    GeoPoint origin,
    double bearingDeg,
    double distanceKm,
  ) {
    final delta = distanceKm / earthRadiusKm;
    final theta = _rad(bearingDeg);
    final phi1 = _rad(origin.latitude);
    final lambda1 = _rad(origin.longitude);
    final phi2 = math.asin(math.sin(phi1) * math.cos(delta) +
        math.cos(phi1) * math.sin(delta) * math.cos(theta));
    final lambda2 = lambda1 +
        math.atan2(math.sin(theta) * math.sin(delta) * math.cos(phi1),
            math.cos(delta) - math.sin(phi1) * math.sin(phi2));
    return GeoPoint(_deg(phi2), (_deg(lambda2) + 540) % 360 - 180);
  }

  /// Normalises any angle to the range [0, 360).
  static double normalizeBearing(double deg) => (deg % 360 + 360) % 360;

  static const _cardinals = [
    'N', 'NNE', 'NE', 'ENE', 'E', 'ESE', 'SE', 'SSE', //
    'S', 'SSW', 'SW', 'WSW', 'W', 'WNW', 'NW', 'NNW',
  ];

  /// 16-point compass label for a bearing, e.g. 225 → "SW".
  static String cardinal(double bearingDeg) {
    final index = ((normalizeBearing(bearingDeg) + 11.25) / 22.5).floor() % 16;
    return _cardinals[index];
  }
}
