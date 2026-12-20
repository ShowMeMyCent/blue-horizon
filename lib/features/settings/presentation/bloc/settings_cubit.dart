import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../vessel_monitoring/domain/vessel_status_policy.dart';
import '../../domain/app_settings.dart';

class SettingsState extends Equatable {
  const SettingsState({required this.settings, this.error, this.saved = false});

  final AppSettings settings;
  final String? error;

  /// True right after a successful save (for confirmation feedback).
  final bool saved;

  @override
  List<Object?> get props => [settings, error, saved];
}

class SettingsCubit extends Cubit<SettingsState> {
  SettingsCubit(this._repository)
      : super(SettingsState(settings: _repository.current));

  final SettingsRepository _repository;

  Future<void> _save(AppSettings next) async {
    try {
      await _repository.save(next);
      emit(SettingsState(settings: next, saved: true));
    } on ArgumentError catch (e) {
      emit(SettingsState(settings: state.settings, error: '${e.message}'));
    }
  }

  Future<void> updateThresholds(StatusThresholds thresholds) {
    final problem = thresholds.validate();
    if (problem != null) {
      emit(SettingsState(settings: state.settings, error: problem));
      return Future.value();
    }
    return _save(state.settings.copyWith(thresholds: thresholds));
  }

  Future<void> setDefaultRadius(double km) =>
      _save(state.settings.copyWith(defaultRadiusKm: km));

  Future<void> setEmergencyPopups(bool enabled) =>
      _save(state.settings.copyWith(emergencyPopups: enabled));

  Future<void> setNearbyWeatherSamples(bool enabled) =>
      _save(state.settings.copyWith(showNearbyWeatherSamples: enabled));
}
