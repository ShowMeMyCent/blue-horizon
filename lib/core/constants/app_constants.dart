/// Product-level defaults. Operator-tunable values live in `AppSettings`.
abstract final class AppConstants {
  static const appName = 'BlueHorizon';
  static const appTagline = 'Maritime emergency monitoring';

  /// Transmitters report GPS every 2 hours while idle.
  static const defaultReportInterval = Duration(hours: 2);
  static const defaultStaleAfter = Duration(hours: 2, minutes: 30);
  static const defaultOfflineAfter = Duration(hours: 6);

  static const defaultSearchRadiusKm = 10.0;
  static const minSearchRadiusKm = 2.0;
  static const maxSearchRadiusKm = 50.0;

  /// How often vessel status is re-evaluated against the thresholds.
  static const statusEvaluationPeriod = Duration(seconds: 30);

  static const recentActivityLimit = 30;
}
