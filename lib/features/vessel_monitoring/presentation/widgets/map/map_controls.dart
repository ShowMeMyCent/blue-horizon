import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/map/map_config.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../marine_weather/presentation/widgets/direction_indicator.dart';
import '../../bloc/map_layers_cubit.dart';

/// Compact vertical control strip: zoom, current location, fit fleet and
/// the layer selector.
class MapControls extends StatelessWidget {
  const MapControls({
    super.key,
    required this.config,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onLocate,
    required this.onFitAll,
    this.locating = false,
    this.showTrackingControls = false,
  });

  final MapConfig config;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onLocate;
  final VoidCallback onFitAll;
  final bool locating;
  final bool showTrackingControls;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      elevation: 2,
      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Button(icon: Icons.add, tooltip: 'Zoom in', onTap: onZoomIn),
          const Divider(height: 1),
          _Button(icon: Icons.remove, tooltip: 'Zoom out', onTap: onZoomOut),
          const Divider(height: 1),
          _Button(
            icon: Icons.my_location,
            tooltip: 'My current location',
            onTap: locating ? null : onLocate,
            busy: locating,
          ),
          const Divider(height: 1),
          _Button(
            icon: Icons.zoom_out_map,
            tooltip: 'Show all vessels',
            onTap: onFitAll,
          ),
          const Divider(height: 1),
          MenuAnchor(
            alignmentOffset: const Offset(-300, -44),
            builder: (context, controller, _) => _Button(
              icon: Icons.layers_outlined,
              tooltip: 'Map layers',
              onTap: () =>
                  controller.isOpen ? controller.close() : controller.open(),
            ),
            menuChildren: [
              LayerSelector(
                config: config,
                showTrackingControls: showTrackingControls,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Button extends StatelessWidget {
  const _Button({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.busy = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        child: SizedBox.square(
          dimension: 40,
          child: Center(
            child: busy
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(icon, size: 20, color: AppColors.textPrimary),
          ),
        ),
      ),
    );
  }
}

/// Layer toggles. Sources that are not configured are shown disabled
/// instead of pretending the data exists.
class LayerSelector extends StatelessWidget {
  const LayerSelector({
    super.key,
    required this.config,
    this.showTrackingControls = false,
  });

  final MapConfig config;
  final bool showTrackingControls;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 290,
      child: BlocBuilder<MapLayersCubit, MapLayersState>(
        builder: (context, s) {
          final cubit = context.read<MapLayersCubit>();
          return Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Map layers', style: theme.textTheme.titleSmall),
                Text(
                  'Base: OpenStreetMap data via '
                  '${Uri.tryParse(config.styleUrl)?.host ?? 'custom style'}',
                  style: theme.textTheme.bodySmall,
                ),
                const _Header('Marine'),
                _Toggle(
                  label: 'Bathymetry (depth)',
                  value: s.bathymetry,
                  onChanged:
                      config.hasBathymetry ? cubit.toggleBathymetry : null,
                  note: config.styleProvidesBathymetry
                      ? 'Depth bands, contours and seafloor relief from the '
                          'map style (light = shallow, dark = deep). '
                          'Not for navigation.'
                      : config.hasVectorBathymetry
                          ? 'Depth bands from 200 m to below 6000 m '
                              '(light = shallow, dark = deep). Water shallower '
                              'than 50 m is not in the source. '
                              'Not for navigation.'
                          : config.hasBathymetry
                              ? 'GEBCO grid, GEBCO colour ramp (light = shallow, '
                                  'dark blue = deep). Not for navigation.'
                              : 'Not configured (BH_BATHYMETRY_TILE_URL).',
                ),
                if (s.bathymetry &&
                    (config.hasRasterBathymetry || config.hasVectorBathymetry))
                  _Opacity(
                    value: s.bathymetryOpacity,
                    onChanged: cubit.setBathymetryOpacity,
                  ),
                _Toggle(
                  label: 'Nautical marks',
                  value: s.nautical,
                  onChanged: config.hasSeamarks ? cubit.toggleNautical : null,
                  note: config.hasSeamarks
                      ? 'OpenSeaMap buoys, lights and harbours. Community data, '
                          'sparse in Indonesian waters; supplementary only.'
                      : 'Not configured (BH_SEAMARK_TILE_URL).',
                ),
                const _Header('Weather (selected vessel)'),
                _Toggle(
                  label: 'Wind',
                  value: s.wind,
                  dot: FlowKind.wind.color,
                  onChanged: cubit.toggleWind,
                ),
                _Toggle(
                  label: 'Waves',
                  value: s.waves,
                  dot: FlowKind.wave.color,
                  onChanged: cubit.toggleWaves,
                ),
                _Toggle(
                  label: 'Ocean current',
                  value: s.current,
                  dot: FlowKind.current.color,
                  onChanged: cubit.toggleCurrent,
                ),
                if (s.anyWeather)
                  _Opacity(
                    value: s.weatherOpacity,
                    onChanged: cubit.setWeatherOpacity,
                  ),
                Text(
                  'Arrows point where the flow is going. Forecast model data.',
                  style: theme.textTheme.bodySmall,
                ),
                if (showTrackingControls) ...[
                  const _Header('Tracking'),
                  _Toggle(
                    label: 'Show track (24 h)',
                    value: s.showTrack,
                    onChanged: cubit.toggleTrack,
                  ),
                  _Toggle(
                    label: 'Follow selected vessel',
                    value: s.followSelected,
                    onChanged: cubit.toggleFollow,
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: AppSpacing.md, bottom: 2),
        child: Text(
          text.toUpperCase(),
          style: Theme.of(context).textTheme.labelSmall,
        ),
      );
}

class _Toggle extends StatelessWidget {
  const _Toggle({
    required this.label,
    required this.value,
    required this.onChanged,
    this.note,
    this.dot,
  });

  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? note;
  final Color? dot;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (dot != null) ...[
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
            ],
            Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
            Switch(
              value: value && onChanged != null,
              onChanged: onChanged,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ],
        ),
        if (note != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(note!, style: theme.textTheme.bodySmall),
          ),
      ],
    );
  }
}

class _Opacity extends StatelessWidget {
  const _Opacity({required this.value, required this.onChanged});

  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text('Opacity', style: Theme.of(context).textTheme.bodySmall),
        Expanded(
          child: Slider(
            value: value,
            min: 0.1,
            max: 1,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}
