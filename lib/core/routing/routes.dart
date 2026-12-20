abstract final class Routes {
  static const login = '/login';
  static const overview = '/overview';
  static const vessels = '/vessels';
  static const weather = '/weather';
  static const emergency = '/emergency';
  static const analytics = '/analytics';
  static const settings = '/settings';

  static String vesselHistory(String deviceId) =>
      '$vessels/${Uri.encodeComponent(deviceId)}/history';

  static String emergencyDetail(String id) =>
      '$emergency/${Uri.encodeComponent(id)}';
}
