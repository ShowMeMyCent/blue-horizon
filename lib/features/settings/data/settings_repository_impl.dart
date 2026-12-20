import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import '../../vessel_monitoring/domain/vessel_status_policy.dart';
import '../domain/app_settings.dart';

class SettingsRepositoryImpl implements SettingsRepository {
  SettingsRepositoryImpl(this._prefs);

  static const _interval = 'bh.settings.intervalMin';
  static const _stale = 'bh.settings.staleMin';
  static const _offline = 'bh.settings.offlineMin';
  static const _radius = 'bh.settings.radiusKm';
  static const _popups = 'bh.settings.popups';
  static const _nearby = 'bh.settings.nearby';

  final SharedPreferences _prefs;
  final _changes = StreamController<AppSettings>.broadcast();
  AppSettings _current = const AppSettings();

  @override
  AppSettings get current => _current;

  @override
  Stream<AppSettings> get changes => _changes.stream;

  @override
  Future<void> load() async {
    const d = AppSettings();
    Duration minutes(String key, Duration fallback) =>
        Duration(minutes: _prefs.getInt(key) ?? fallback.inMinutes);
    final thresholds = StatusThresholds(
      expectedInterval: minutes(_interval, d.thresholds.expectedInterval),
      staleAfter: minutes(_stale, d.thresholds.staleAfter),
      offlineAfter: minutes(_offline, d.thresholds.offlineAfter),
    );
    _current = AppSettings(
      // Fall back to defaults if stored values are inconsistent.
      thresholds: thresholds.validate() == null ? thresholds : d.thresholds,
      defaultRadiusKm: _prefs.getDouble(_radius) ?? d.defaultRadiusKm,
      emergencyPopups: _prefs.getBool(_popups) ?? d.emergencyPopups,
      showNearbyWeatherSamples:
          _prefs.getBool(_nearby) ?? d.showNearbyWeatherSamples,
    );
  }

  @override
  Future<void> save(AppSettings settings) async {
    final problem = settings.thresholds.validate();
    if (problem != null) throw ArgumentError(problem);
    final t = settings.thresholds;
    await Future.wait([
      _prefs.setInt(_interval, t.expectedInterval.inMinutes),
      _prefs.setInt(_stale, t.staleAfter.inMinutes),
      _prefs.setInt(_offline, t.offlineAfter.inMinutes),
      _prefs.setDouble(_radius, settings.defaultRadiusKm),
      _prefs.setBool(_popups, settings.emergencyPopups),
      _prefs.setBool(_nearby, settings.showNearbyWeatherSamples),
    ]);
    _current = settings;
    _changes.add(settings);
  }
}
