import 'package:geolocator/geolocator.dart';

import '../utils/geo.dart';

class UserLocationException implements Exception {
  const UserLocationException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// The operator's own device position for the map's "current location"
/// control. Requests permission when needed; never used for vessel data.
class UserLocationService {
  const UserLocationService();

  Future<GeoPoint> current() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const UserLocationException('Location services are turned off.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw const UserLocationException(
        'Location permission was not granted.',
      );
    }
    final p = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 15),
      ),
    );
    return GeoPoint(p.latitude, p.longitude);
  }
}
