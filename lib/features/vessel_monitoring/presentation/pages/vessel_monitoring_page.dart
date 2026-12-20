import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/map/map_config.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/geo.dart';
import '../../../../shared/models/vessel.dart';
import '../../../marine_weather/presentation/bloc/marine_weather_bloc.dart';
import '../../domain/vessel_repository.dart';
import '../bloc/map_layers_cubit.dart';
import '../bloc/vessel_bloc.dart';
import '../bloc/vessel_history_bloc.dart';
import '../widgets/map/map_geojson.dart';
import '../widgets/map/map_legend.dart';
import '../widgets/map/vessel_map.dart';
import '../widgets/vessel_detail_panel.dart';
import '../widgets/vessel_list_panel.dart';

/// The primary monitoring screen.
class VesselMonitoringPage extends StatelessWidget {
  const VesselMonitoringPage({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      return c.maxWidth >= 900 ? const _WideLayout() : const _NarrowLayout();
    });
  }
}

class _WideLayout extends StatelessWidget {
  const _WideLayout();

  @override
  Widget build(BuildContext context) {
    final hasSelection =
        context.select<VesselBloc, bool>((b) => b.state.selected != null);
    final bloc = context.read<VesselBloc>();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(
          width: 320,
          child: ColoredBox(color: AppColors.surface, child: VesselListPanel()),
        ),
        const VerticalDivider(width: 1),
        Expanded(
          child: _MapArea(onVesselTap: (id) => bloc.add(VesselSelected(id))),
        ),
        if (hasSelection) ...[
          const VerticalDivider(width: 1),
          SizedBox(
            width: 400,
            child: ColoredBox(
              color: AppColors.surface,
              child: VesselDetailPanel(
                onClose: () => bloc.add(const VesselSelected(null)),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _NarrowLayout extends StatelessWidget {
  const _NarrowLayout();

  void _open(BuildContext context, String id) {
    final bloc = context.read<VesselBloc>()..add(VesselSelected(id));
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => MultiBlocProvider(
        providers: [
          BlocProvider.value(value: bloc),
          BlocProvider.value(value: context.read<MarineWeatherBloc>()),
        ],
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.6,
          minChildSize: 0.3,
          maxChildSize: 0.95,
          builder: (sheetContext, controller) => VesselDetailPanel(
            scrollController: controller,
            onClose: () => Navigator.of(sheetContext).pop(),
          ),
        ),
      ),
    );
  }

  void _openList(BuildContext context) {
    final bloc = context.read<VesselBloc>();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => BlocProvider.value(
        value: bloc,
        child: SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * 0.75,
          child: VesselListPanel(
            onVesselTap: (id) {
              Navigator.of(sheetContext).pop();
              _open(context, id);
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!sl<MapConfig>().enabled) {
      // Without a map, the list is the primary view.
      return ColoredBox(
        color: AppColors.surface,
        child: VesselListPanel(onVesselTap: (id) => _open(context, id)),
      );
    }
    return Stack(
      children: [
        _MapArea(onVesselTap: (id) => _open(context, id)),
        const Positioned(
          left: AppSpacing.md,
          top: AppSpacing.md,
          right: 64,
          child: Align(alignment: Alignment.topLeft, child: MapLegend()),
        ),
        Positioned(
          right: AppSpacing.lg,
          bottom: AppSpacing.lg,
          child: FloatingActionButton.extended(
            heroTag: 'vessel-list',
            onPressed: () => _openList(context),
            icon: const Icon(Icons.list_rounded),
            label: const Text('Vessels'),
          ),
        ),
      ],
    );
  }
}

/// Map bound to the vessel and weather blocs. Weather arrows show the
/// forecast at the selected vessel plus any samples on the radius circle.
class _MapArea extends StatelessWidget {
  const _MapArea({required this.onVesselTap});

  final ValueChanged<String> onVesselTap;

  static List<WeatherPoint> _weatherPoints(MarineWeatherState w) => [
        if (w.target != null && w.conditions != null)
          WeatherPoint(w.target!, w.conditions!),
        for (final s in w.samples) WeatherPoint(s.gridPoint, s),
      ];

  @override
  Widget build(BuildContext context) {
    final showTrack =
        context.select<MapLayersCubit, bool>((c) => c.state.showTrack);
    return BlocBuilder<VesselBloc, VesselState>(
      buildWhen: (a, b) =>
          a.vessels != b.vessels || a.selectedId != b.selectedId,
      builder: (context, vessels) =>
          BlocBuilder<MarineWeatherBloc, MarineWeatherState>(
        buildWhen: (a, b) =>
            a.radiusKm != b.radiusKm ||
            a.samples != b.samples ||
            a.conditions != b.conditions ||
            a.target != b.target,
        builder: (context, weather) {
          final selected = vessels.selected;
          Widget map(List<GeoPoint> track) => VesselMap(
                vessels: vessels.vessels.values.toList(),
                selectedId: vessels.selectedId,
                radiusKm: weather.radiusKm,
                weather: selected == null ? const [] : _weatherPoints(weather),
                track: track,
                onVesselTap: onVesselTap,
                showTrackingControls: true,
              );
          return Stack(
            children: [
              if (showTrack && selected != null)
                _SelectedTrack(vessel: selected, builder: map)
              else
                map(const []),
              if (context.screenWidth >= 900)
                const Positioned(left: 12, bottom: 24, child: MapLegend()),
            ],
          );
        },
      ),
    );
  }
}

/// Loads the selected vessel's last 24 h through the existing
/// [VesselHistoryBloc] and appends live positions as they arrive.
class _SelectedTrack extends StatelessWidget {
  const _SelectedTrack({required this.vessel, required this.builder});

  final TrackedVessel vessel;
  final Widget Function(List<GeoPoint> track) builder;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      key: ValueKey(vessel.id),
      create: (_) => VesselHistoryBloc(
        repository: sl<VesselRepository>(),
        deviceId: vessel.id,
      )..add(const VesselHistoryRequested(Duration(days: 1))),
      child: BlocBuilder<VesselHistoryBloc, VesselHistoryState>(
        builder: (context, history) {
          final track = history.packets.map((p) => p.position).toList();
          final live = vessel.position;
          if (live != null && (track.isEmpty || track.last != live)) {
            track.add(live);
          }
          return builder(track);
        },
      ),
    );
  }
}

extension on BuildContext {
  double get screenWidth => MediaQuery.sizeOf(this).width;
}
