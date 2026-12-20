import 'package:equatable/equatable.dart';

import '../../../core/constants/app_constants.dart';
import '../../vessel_monitoring/domain/vessel_status_policy.dart';

class AppSettings extends Equatable {
  const AppSettings({
    this.thresholds = const StatusThresholds(),
    this.defaultRadiusKm = AppConstants.defaultSearchRadiusKm,
    this.emergencyPopups = true,
    this.showNearbyWeatherSamples = true,
  });

  final StatusThresholds thresholds;
  final double defaultRadiusKm;

  /// Show a blocking dialog (in addition to the banner) for new SOS events.
  final bool emergencyPopups;

  /// Query extra forecast points on the search-radius circle.
  final bool showNearbyWeatherSamples;

  AppSettings copyWith({
    StatusThresholds? thresholds,
    double? defaultRadiusKm,
    bool? emergencyPopups,
    bool? showNearbyWeatherSamples,
  }) =>
      AppSettings(
        thresholds: thresholds ?? this.thresholds,
        defaultRadiusKm: defaultRadiusKm ?? this.defaultRadiusKm,
        emergencyPopups: emergencyPopups ?? this.emergencyPopups,
        showNearbyWeatherSamples:
            showNearbyWeatherSamples ?? this.showNearbyWeatherSamples,
      );

  @override
  List<Object> get props =>
      [thresholds, defaultRadiusKm, emergencyPopups, showNearbyWeatherSamples];
}

abstract class SettingsRepository {
  AppSettings get current;
  Stream<AppSettings> get changes;
  Future<void> load();
  Future<void> save(AppSettings settings);
}
