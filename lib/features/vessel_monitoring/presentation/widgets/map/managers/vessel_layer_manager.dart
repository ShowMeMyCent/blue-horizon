import 'package:maplibre_gl/maplibre_gl.dart';

import '../../../../../../core/theme/app_colors.dart';
import '../map_icons.dart';
import 'geojson_source.dart';

String hex(int argb) =>
    '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

/// Vessel markers, SOS halo, selection radius, track and the operator's own
/// location. Installed in two passes so weather arrows can sit between the
/// underlays (radius, track) and the markers, never covering a vessel.
class VesselLayerManager {
  VesselLayerManager({required this.labelFont});

  final String labelFont;

  final radius = GeoJsonSource('bh-radius');
  final track = GeoJsonSource('bh-track');
  final vessels = GeoJsonSource('bh-vessels');
  final user = GeoJsonSource('bh-user');

  static const vesselLayer = 'bh-vessels-layer';
  static const haloLayer = 'bh-sos-halo';

  static final _primary = hex(AppColors.primary.value);
  static final _emergency = hex(AppColors.emergency.value);
  static final _text = hex(AppColors.textPrimary.value);

  Future<void> installUnderlays(MapLibreMapController c) async {
    await radius.add(c);
    await track.add(c);
    final isEmergency = ['get', 'emergency'];
    await c.addFillLayer(
      radius.id,
      'bh-radius-fill',
      FillLayerProperties(
        fillColor: ['case', isEmergency, _emergency, _primary],
        fillOpacity: 0.07,
      ),
      enableInteraction: false,
    );
    await c.addLineLayer(
      radius.id,
      'bh-radius-line',
      LineLayerProperties(
        lineColor: ['case', isEmergency, _emergency, _primary],
        lineWidth: 2,
        lineOpacity: 0.75,
      ),
      enableInteraction: false,
    );
    await c.addLineLayer(
      track.id,
      'bh-track-line',
      LineLayerProperties(
        lineColor: _primary,
        lineWidth: 3,
        lineOpacity: 0.85,
        lineJoin: 'round',
        lineCap: 'round',
      ),
      enableInteraction: false,
    );
  }

  Future<void> installMarkers(MapLibreMapController c) async {
    await vessels.add(c);
    await user.add(c);
    await c.addCircleLayer(
      vessels.id,
      haloLayer,
      CircleLayerProperties(
        circleRadius: 22,
        circleColor: _emergency,
        circleOpacity: 0.18,
        circleStrokeColor: _emergency,
        circleStrokeWidth: 1.5,
      ),
      filter: [
        '==',
        ['get', 'status'],
        'emergency'
      ],
      enableInteraction: false,
    );
    await c.addSymbolLayer(
      vessels.id,
      vesselLayer,
      SymbolLayerProperties(
        iconImage: ['get', 'icon'],
        iconSize: 1 / MapIcons.pixelRatio,
        iconAnchor: 'bottom',
        iconAllowOverlap: true,
        iconIgnorePlacement: true,
        textField: ['get', 'label'],
        textFont: [labelFont],
        textSize: 11,
        textAnchor: 'top',
        textOffset: [0, 0.3],
        textOptional: true,
        textColor: [
          'case',
          [
            '==',
            ['get', 'status'],
            'emergency'
          ],
          _emergency,
          _text,
        ],
        textHaloColor: '#ffffff',
        textHaloWidth: 1.5,
      ),
    );
    await c.addSymbolLayer(
      user.id,
      'bh-user-layer',
      const SymbolLayerProperties(
        iconImage: MapIcons.userLocation,
        iconSize: 1 / MapIcons.pixelRatio,
        iconAllowOverlap: true,
        iconIgnorePlacement: true,
      ),
      enableInteraction: false,
    );
  }
}
