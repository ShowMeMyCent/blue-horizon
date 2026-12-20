import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../../../../../core/di/injector.dart';
import '../../../../../core/map/map_config.dart';
import '../../../../../core/map/user_location_service.dart';
import '../../../../../core/utils/geo.dart';
import '../../../../../shared/models/vessel.dart';
import '../../../../../shared/models/vessel_status.dart';
import '../../bloc/map_layers_cubit.dart';
import 'managers/marine_layer_manager.dart';
import 'managers/vessel_layer_manager.dart';
import 'managers/weather_overlay_manager.dart';
import 'map_controls.dart';
import 'map_geojson.dart';
import 'map_icons.dart';
import 'map_unavailable_view.dart';

LatLng _latLng(GeoPoint p) => LatLng(p.latitude, p.longitude);

/// MapLibre map of the fleet. Rendering only: all data comes in through the
/// constructor (from the existing blocs) and is pushed to GeoJSON sources by
/// the layer managers; layer visibility comes from [MapLayersCubit].
class VesselMap extends StatefulWidget {
  const VesselMap({
    super.key,
    required this.vessels,
    this.selectedId,
    this.onVesselTap,
    this.radiusKm,
    this.weather = const [],
    this.track = const [],
    this.focus,
    this.showControls = true,
    this.showTrackingControls = false,
  });

  final List<TrackedVessel> vessels;
  final String? selectedId;
  final ValueChanged<String>? onVesselTap;

  /// Radius drawn around the selected vessel; `null` hides it.
  final double? radiusKm;

  /// Forecasts to draw as wind / wave / current arrows.
  final List<WeatherPoint> weather;
  final List<GeoPoint> track;

  /// Overrides the initial camera target (e.g. emergency position).
  final GeoPoint? focus;
  final bool showControls;

  /// Shows "track" and "follow" toggles in the layer selector.
  final bool showTrackingControls;

  @override
  State<VesselMap> createState() => _VesselMapState();
}

class _VesselMapState extends State<VesselMap> {
  static const _defaultCenter = GeoPoint(-8.55, 112.15);

  late final MapConfig _config = sl<MapConfig>();
  late final _marine = MarineLayerManager(_config);
  late final _vesselLayers = VesselLayerManager(labelFont: _config.labelFont);
  late final _weatherLayers =
      WeatherOverlayManager(labelFont: _config.labelFont);

  MapLibreMapController? _controller;
  bool _styleReady = false;
  bool _locating = false;
  GeoPoint? _userPosition;

  TrackedVessel? get _selected => widget.selectedId == null
      ? null
      : widget.vessels.where((v) => v.id == widget.selectedId).firstOrNull;

  @override
  void didUpdateWidget(VesselMap old) {
    super.didUpdateWidget(old);
    if (!_styleReady) return;
    unawaited(_syncData());
    final pos = _selected?.position;
    final oldSelected =
        old.vessels.where((v) => v.id == old.selectedId).firstOrNull;
    if (pos != null && widget.selectedId != old.selectedId) {
      _moveTo(pos);
    } else if (pos != null &&
        oldSelected?.position != pos &&
        context.read<MapLayersCubit>().state.followSelected) {
      _moveTo(pos);
    }
    if (widget.focus != null && widget.focus != old.focus) {
      _moveTo(widget.focus!);
    }
  }

  @override
  void dispose() {
    _controller?.onFeatureTapped.remove(_onFeatureTapped);
    super.dispose();
  }

  void _onMapCreated(MapLibreMapController c) {
    _controller = c;
    c.onFeatureTapped.add(_onFeatureTapped);
  }

  Future<void> _onStyleLoaded() async {
    final c = _controller;
    if (c == null) return;
    try {
      for (final e in (await MapIcons.all()).entries) {
        await c.addImage(e.key, e.value);
      }
      // Order matters: later layers draw on top. Marine rasters → radius &
      // track → weather arrows → SOS halo & vessel markers.
      await _marine.install(c);
      await _vesselLayers.installUnderlays(c);
      await _weatherLayers.install(c);
      await _vesselLayers.installMarkers(c);
    } on Object catch (e) {
      debugPrint('Map layer setup failed: $e');
      return;
    }
    if (!mounted) return;
    _styleReady = true;
    final layers = context.read<MapLayersCubit>().state;
    await _applyLayers(layers);
    await _syncData();
    if (widget.focus == null) _fitAll();
  }

  void _onFeatureTapped(
    dynamic id,
    math.Point<double> point,
    LatLng coordinates,
    String layerId,
  ) {
    if (layerId == VesselLayerManager.vesselLayer && id != null) {
      widget.onVesselTap?.call('$id');
    }
  }

  Future<void> _applyLayers(MapLayersState s) async {
    final c = _controller;
    if (c == null || !_styleReady) return;
    await _marine.apply(c, s);
    await _weatherLayers.apply(c, s);
  }

  Future<void> _syncData() async {
    final c = _controller;
    if (c == null) return;
    final selected = _selected;
    final pos = selected?.position;
    final radius = widget.radiusKm;
    await _vesselLayers.vessels.set(
      c,
      MapGeoJson.vessels(widget.vessels, selectedId: widget.selectedId),
    );
    await _vesselLayers.radius.set(
      c,
      pos == null || radius == null
          ? MapGeoJson.empty
          : MapGeoJson.radius(
              pos,
              radius,
              emergency: selected!.status == VesselStatus.emergency,
            ),
    );
    await _vesselLayers.track.set(c, MapGeoJson.track(widget.track));
    await _vesselLayers.user.set(c, MapGeoJson.point(_userPosition));
    await _weatherLayers.update(c, widget.weather);
  }

  void _moveTo(GeoPoint p, {double? zoom}) {
    final c = _controller;
    if (c == null) return;
    unawaited(c.animateCamera(zoom == null
        ? CameraUpdate.newLatLng(_latLng(p))
        : CameraUpdate.newLatLngZoom(_latLng(p), zoom)));
  }

  void _fitAll() {
    final c = _controller;
    final points = [
      for (final v in widget.vessels)
        if (v.position != null) v.position!,
      ...widget.track,
    ];
    if (c == null || points.isEmpty) return;
    if (points.length == 1) {
      _moveTo(points.first, zoom: 10);
      return;
    }
    var south = points.first.latitude, north = south;
    var west = points.first.longitude, east = west;
    for (final p in points) {
      south = math.min(south, p.latitude);
      north = math.max(north, p.latitude);
      west = math.min(west, p.longitude);
      east = math.max(east, p.longitude);
    }
    unawaited(c.animateCamera(CameraUpdate.newLatLngBounds(
      LatLngBounds(
        southwest: LatLng(south, west),
        northeast: LatLng(north, east),
      ),
      left: 56,
      top: 56,
      right: 56,
      bottom: 56,
    )));
  }

  Future<void> _locate() async {
    setState(() => _locating = true);
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final p = await sl<UserLocationService>().current();
      if (!mounted) return;
      _userPosition = p;
      await _syncData();
      _moveTo(p, zoom: 11);
    } on UserLocationException catch (e) {
      messenger?.showSnackBar(SnackBar(content: Text(e.message)));
    } on Object {
      messenger?.showSnackBar(
        const SnackBar(content: Text('Could not determine your location.')),
      );
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_config.enabled) {
      return const MapUnavailableView(
        reason: 'The map is disabled in this build (BH_MAP_ENABLED=false).',
      );
    }
    final initial = widget.focus ??
        widget.vessels.map((v) => v.position).nonNulls.firstOrNull ??
        _defaultCenter;
    return BlocListener<MapLayersCubit, MapLayersState>(
      listener: (context, s) => unawaited(_applyLayers(s)),
      child: Stack(
        children: [
          MapLibreMap(
            styleString: _config.styleUrl,
            initialCameraPosition: CameraPosition(
              target: _latLng(initial),
              zoom: widget.focus == null ? 8.5 : 10.5,
            ),
            onMapCreated: _onMapCreated,
            onStyleLoadedCallback: () => unawaited(_onStyleLoaded()),
            compassEnabled: true,
            rotateGesturesEnabled: true,
            tiltGesturesEnabled: false,
            attributionButtonPosition: AttributionButtonPosition.bottomRight,
          ),
          if (widget.showControls)
            Positioned(
              right: 12,
              top: 12,
              child: MapControls(
                config: _config,
                locating: _locating,
                showTrackingControls: widget.showTrackingControls,
                onZoomIn: () => unawaited(
                    _controller?.animateCamera(CameraUpdate.zoomIn())),
                onZoomOut: () => unawaited(
                    _controller?.animateCamera(CameraUpdate.zoomOut())),
                onLocate: () => unawaited(_locate()),
                onFitAll: _fitAll,
              ),
            ),
        ],
      ),
    );
  }
}
