import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Which map overlays are visible. Presentation state only: vessel and
/// weather *data* stay in [VesselBloc] / [MarineWeatherBloc].
class MapLayersState extends Equatable {
  const MapLayersState({
    this.bathymetry = false,
    this.bathymetryOpacity = 0.6,
    this.nautical = false,
    this.wind = true,
    this.waves = true,
    this.current = true,
    this.weatherOpacity = 0.9,
    this.showTrack = false,
    this.followSelected = false,
  });

  final bool bathymetry;
  final double bathymetryOpacity;
  final bool nautical;
  final bool wind;
  final bool waves;
  final bool current;
  final double weatherOpacity;

  /// Draw the selected vessel's recent track (last 24 h).
  final bool showTrack;

  /// Keep the camera on the selected vessel as new positions arrive.
  final bool followSelected;

  bool get anyWeather => wind || waves || current;

  MapLayersState copyWith({
    bool? bathymetry,
    double? bathymetryOpacity,
    bool? nautical,
    bool? wind,
    bool? waves,
    bool? current,
    double? weatherOpacity,
    bool? showTrack,
    bool? followSelected,
  }) =>
      MapLayersState(
        bathymetry: bathymetry ?? this.bathymetry,
        bathymetryOpacity: bathymetryOpacity ?? this.bathymetryOpacity,
        nautical: nautical ?? this.nautical,
        wind: wind ?? this.wind,
        waves: waves ?? this.waves,
        current: current ?? this.current,
        weatherOpacity: weatherOpacity ?? this.weatherOpacity,
        showTrack: showTrack ?? this.showTrack,
        followSelected: followSelected ?? this.followSelected,
      );

  @override
  List<Object> get props => [
        bathymetry,
        bathymetryOpacity,
        nautical,
        wind,
        waves,
        current,
        weatherOpacity,
        showTrack,
        followSelected,
      ];
}

class MapLayersCubit extends Cubit<MapLayersState> {
  /// [bathymetryOn]: start with bathymetry visible, e.g. when the base
  /// style is a marine style that includes it.
  MapLayersCubit({bool bathymetryOn = false})
      : super(MapLayersState(bathymetry: bathymetryOn));

  void toggleBathymetry(bool on) => emit(state.copyWith(bathymetry: on));
  void setBathymetryOpacity(double v) =>
      emit(state.copyWith(bathymetryOpacity: v.clamp(0.1, 1.0)));
  void toggleNautical(bool on) => emit(state.copyWith(nautical: on));
  void toggleWind(bool on) => emit(state.copyWith(wind: on));
  void toggleWaves(bool on) => emit(state.copyWith(waves: on));
  void toggleCurrent(bool on) => emit(state.copyWith(current: on));
  void setWeatherOpacity(double v) =>
      emit(state.copyWith(weatherOpacity: v.clamp(0.1, 1.0)));
  void toggleTrack(bool on) => emit(state.copyWith(showTrack: on));
  void toggleFollow(bool on) => emit(state.copyWith(followSelected: on));
}
