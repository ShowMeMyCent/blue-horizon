import 'package:maplibre_gl/maplibre_gl.dart';

import '../../../../../../core/map/bathymetry_style.dart';
import '../../../../../../core/map/map_config.dart';
import '../../../bloc/map_layers_cubit.dart';

/// Base-map tuning plus the optional marine raster overlays (bathymetry and
/// nautical seamarks). Overlays are added hidden and toggled via
/// [MapLayersState]; nothing is shown for a source that is not configured.
class MarineLayerManager {
  MarineLayerManager(this.config);

  final MapConfig config;

  static const bathymetrySource = 'bh-bathymetry';
  static const bathymetryLayer = 'bh-bathymetry-layer';
  static const oceanSource = 'bh-ocean';
  static const depthBandsLayer = 'bh-bathymetry-bands';
  static const seamarkSource = 'bh-seamarks';
  static const seamarkLayer = 'bh-seamarks-layer';

  /// Brand sea colour — keeps water clearly distinct from land in the
  /// default light style.
  static const waterColor = '#CFE3F5';

  bool _hasBathymetry = false;
  List<String> _styleBathymetry = const [];
  bool _hasDepthBands = false;
  bool _hasSeamarks = false;
  MapLayersState? _applied;

  Future<void> install(MapLibreMapController c) async {
    // Bottom-to-top style order.
    final ordered = (await c.getLayerIds()).map((e) => '$e').toList();
    final styleLayers = ordered.toSet();
    final waterIndex = ordered.indexOf(config.waterLayerId);

    if (waterIndex >= 0) {
      await c.setLayerProperties(
        config.waterLayerId,
        FillLayerProperties(
          // With depth bands, the water layer only shows where the source
          // has no data (coastal water < 50 m, lakes): one shade lighter
          // than the shallowest band.
          fillColor: config.hasVectorBathymetry
              ? BathymetryStyle.waterColor(config.bathymetryShallowColor)
              : waterColor,
        ),
      );
    }

    if (config.styleProvidesBathymetry) {
      // Bathymetry is part of the base style: control its existing layers.
      final pattern = RegExp(config.styleBathymetryPattern);
      _styleBathymetry = [
        for (final id in styleLayers)
          if (pattern.hasMatch(id)) id,
      ];
      _hasBathymetry = _styleBathymetry.isNotEmpty;
    } else if (config.hasVectorBathymetry) {
      await c.addSource(
        oceanSource,
        VectorSourceProperties(url: config.bathymetryVectorUrl),
      );
      // Directly above the water layer — below roads, borders and labels.
      final above = waterIndex >= 0 && waterIndex + 1 < ordered.length
          ? ordered[waterIndex + 1]
          : styleLayers.contains(config.firstLabelLayerId)
              ? config.firstLabelLayerId
              : null;
      await c.addFillLayer(
        oceanSource,
        depthBandsLayer,
        FillLayerProperties(
          fillColor: BathymetryStyle.fillColor(
            shallow: config.bathymetryShallowColor,
            deep: config.bathymetryDeepColor,
            field: config.bathymetryDepthField,
          ),
          fillOpacity: 1,
        ),
        sourceLayer: config.bathymetrySourceLayer,
        belowLayerId: above,
        enableInteraction: false,
      );
      _hasDepthBands = true;
      _hasBathymetry = true;
    } else if (config.hasRasterBathymetry) {
      await c.addSource(
        bathymetrySource,
        RasterSourceProperties(
          tiles: [config.bathymetryTileUrl],
          tileSize: 256,
          maxzoom: 12,
          attribution: config.bathymetryAttribution,
        ),
      );
      // Below the style's labels so place names stay readable; all
      // BlueHorizon layers are added later and therefore sit above it.
      await c.addRasterLayer(
        bathymetrySource,
        bathymetryLayer,
        const RasterLayerProperties(rasterOpacity: 0.6),
        belowLayerId: styleLayers.contains(config.firstLabelLayerId)
            ? config.firstLabelLayerId
            : null,
      );
      await c.setLayerVisibility(bathymetryLayer, false);
      _hasBathymetry = true;
    }

    if (config.hasSeamarks) {
      await c.addSource(
        seamarkSource,
        RasterSourceProperties(
          tiles: [config.seamarkTileUrl],
          tileSize: 256,
          minzoom: 6,
          maxzoom: 18,
          attribution: config.seamarkAttribution,
        ),
      );
      await c.addRasterLayer(
        seamarkSource,
        seamarkLayer,
        const RasterLayerProperties(rasterOpacity: 1),
      );
      await c.setLayerVisibility(seamarkLayer, false);
      _hasSeamarks = true;
    }
  }

  Future<void> apply(MapLibreMapController c, MapLayersState s) async {
    final last = _applied;
    _applied = s;
    if (_styleBathymetry.isNotEmpty) {
      if (last?.bathymetry != s.bathymetry) {
        for (final id in _styleBathymetry) {
          await c.setLayerVisibility(id, s.bathymetry);
        }
      }
    } else if (_hasDepthBands) {
      if (last?.bathymetry != s.bathymetry) {
        await c.setLayerVisibility(depthBandsLayer, s.bathymetry);
      }
      if (last?.bathymetryOpacity != s.bathymetryOpacity) {
        await c.setLayerProperties(
          depthBandsLayer,
          FillLayerProperties(fillOpacity: s.bathymetryOpacity),
        );
      }
    } else if (_hasBathymetry) {
      if (last?.bathymetry != s.bathymetry) {
        await c.setLayerVisibility(bathymetryLayer, s.bathymetry);
      }
      if (last?.bathymetryOpacity != s.bathymetryOpacity) {
        await c.setLayerProperties(
          bathymetryLayer,
          RasterLayerProperties(rasterOpacity: s.bathymetryOpacity),
        );
      }
    }
    if (_hasSeamarks && last?.nautical != s.nautical) {
      await c.setLayerVisibility(seamarkLayer, s.nautical);
    }
  }
}
