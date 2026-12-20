import 'package:maplibre_gl/maplibre_gl.dart';

import '../../../../../marine_weather/presentation/widgets/direction_indicator.dart';
import '../../../bloc/map_layers_cubit.dart';
import '../map_geojson.dart';
import '../map_icons.dart';
import 'geojson_source.dart';
import 'vessel_layer_manager.dart';

/// Wind, wave and current arrows from the existing marine-weather data
/// (forecast at the selected vessel plus optional circle samples). Each kind
/// is its own toggleable layer. Arrows are shifted below their anchor point
/// in screen space (wind left, waves centre, current right) so they never
/// sit on top of the vessel pin.
class WeatherOverlayManager {
  WeatherOverlayManager({required this.labelFont});

  final String labelFont;
  final source = GeoJsonSource('bh-weather');
  MapLayersState? _applied;

  static String layerId(FlowKind k) => 'bh-weather-${k.name}';

  static const _offsets = {
    FlowKind.wind: [-28.0, 24.0],
    FlowKind.wave: [0.0, 24.0],
    FlowKind.current: [28.0, 24.0],
  };

  /// GeoJSON `kind` values per flow (see [MapGeoJson.weatherArrows]).
  static const _kindKey = {
    FlowKind.wind: 'wind',
    FlowKind.wave: 'wave',
    FlowKind.current: 'current',
  };

  Future<void> install(MapLibreMapController c) async {
    await source.add(c);
    for (final k in FlowKind.values) {
      final offset = _offsets[k]!;
      await c.addSymbolLayer(
        source.id,
        layerId(k),
        SymbolLayerProperties(
          iconImage: MapIcons.arrow(k),
          iconSize: 1 / MapIcons.pixelRatio,
          // Map alignment: rotation is a true geographic bearing that stays
          // correct when the map itself is rotated.
          iconRotate: ['get', 'rotation'],
          iconRotationAlignment: 'map',
          iconAllowOverlap: true,
          iconIgnorePlacement: true,
          iconTranslate: offset,
          iconTranslateAnchor: 'viewport',
          textField: ['get', 'label'],
          textFont: [labelFont],
          textSize: 10,
          textColor: hex(k.color.value),
          textHaloColor: '#ffffff',
          textHaloWidth: 1.5,
          textAllowOverlap: true,
          textIgnorePlacement: true,
          textTranslate: [offset[0], offset[1] + 17],
          textTranslateAnchor: 'viewport',
        ),
        filter: [
          '==',
          ['get', 'kind'],
          _kindKey[k]
        ],
        enableInteraction: false,
      );
    }
  }

  Future<void> update(MapLibreMapController c, List<WeatherPoint> points) =>
      source.set(c, MapGeoJson.weatherArrows(points));

  Future<void> apply(MapLibreMapController c, MapLayersState s) async {
    final last = _applied;
    _applied = s;
    final visible = {
      FlowKind.wind: s.wind,
      FlowKind.wave: s.waves,
      FlowKind.current: s.current,
    };
    for (final k in FlowKind.values) {
      final lastVisible = last == null
          ? null
          : {
              FlowKind.wind: last.wind,
              FlowKind.wave: last.waves,
              FlowKind.current: last.current,
            }[k];
      if (lastVisible != visible[k]) {
        await c.setLayerVisibility(layerId(k), visible[k]!);
      }
      if (last?.weatherOpacity != s.weatherOpacity) {
        await c.setLayerProperties(
          layerId(k),
          SymbolLayerProperties(
            iconOpacity: s.weatherOpacity,
            textOpacity: s.weatherOpacity,
          ),
        );
      }
    }
  }
}
