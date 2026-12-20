import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/page_body.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/models/vessel.dart';
import '../../../../shared/widgets/charts.dart';
import '../../../vessel_monitoring/presentation/bloc/vessel_bloc.dart';
import '../../domain/marine_conditions.dart';
import '../bloc/marine_weather_bloc.dart';
import '../widgets/direction_indicator.dart';
import '../widgets/marine_conditions_panel.dart';
import '../widgets/radius_control.dart';

/// Forecast conditions around a chosen vessel. Uses the same selection as
/// the monitoring map.
class MarineWeatherPage extends StatelessWidget {
  const MarineWeatherPage({super.key});

  @override
  Widget build(BuildContext context) {
    final vessels = context.select<VesselBloc, List<TrackedVessel>>(
        (b) => b.state.visible.where((v) => v.position != null).toList());
    final selectedId =
        context.select<VesselBloc, String?>((b) => b.state.selectedId);
    final valid = vessels.any((v) => v.id == selectedId) ? selectedId : null;

    return PageBody(
      title: 'Marine Weather',
      subtitle:
          'Forecast/model data at vessel positions — not onboard measurements',
      actions: [
        SizedBox(
          width: 300,
          child: DropdownButtonFormField<String>(
            value: valid,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Vessel'),
            items: [
              for (final v in vessels)
                DropdownMenuItem(
                    value: v.id, child: Text('${v.name} · ${v.id}')),
            ],
            onChanged: (id) =>
                context.read<VesselBloc>().add(VesselSelected(id)),
          ),
        ),
      ],
      children: [
        if (valid == null)
          const SectionCard(
            child: EmptyState(
              icon: Icons.waves_outlined,
              title: 'Select a vessel',
              message: 'The forecast is requested for the vessel\'s last '
                  'known position.',
            ),
          )
        else ...[
          const ResponsiveRow(
            flex: [2, 3],
            children: [
              SectionCard(child: MarineConditionsPanel()),
              _ForecastCharts(),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          const ResponsiveRow(
            flex: [2, 3],
            children: [
              SectionCard(child: RadiusControl()),
              _SamplesCard(),
            ],
          ),
        ],
      ],
    );
  }
}

class _ForecastCharts extends StatelessWidget {
  const _ForecastCharts();

  @override
  Widget build(BuildContext context) {
    return BlocSelector<MarineWeatherBloc, MarineWeatherState,
        MarineConditions?>(
      selector: (s) => s.conditions,
      builder: (context, c) {
        final hourly = c?.hourly ?? const <HourlyMarinePoint>[];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionCard(
              title: 'Wave height — next 24 h',
              subtitle: 'Model forecast, metres',
              child: TimeSeriesChart(
                unit: 'm',
                color: AppColors.wave,
                minY: 0,
                height: 170,
                points: [
                  for (final h in hourly)
                    if (h.waveHeight != null) TimePoint(h.time, h.waveHeight!),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            SectionCard(
              title: 'Wind speed — next 24 h',
              subtitle: 'Model forecast at 10 m, knots',
              child: TimeSeriesChart(
                unit: 'kn',
                color: AppColors.wind,
                minY: 0,
                height: 170,
                points: [
                  for (final h in hourly)
                    if (h.windSpeed != null) TimePoint(h.time, h.windSpeed!),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SamplesCard extends StatelessWidget {
  const _SamplesCard();

  static const _labels = ['North', 'East', 'South', 'West'];

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MarineWeatherBloc, MarineWeatherState>(
      buildWhen: (a, b) =>
          a.samples != b.samples ||
          a.samplesLoading != b.samplesLoading ||
          a.nearbyEnabled != b.nearbyEnabled ||
          a.radiusKm != b.radiusKm,
      builder: (context, state) {
        final theme = Theme.of(context);
        String m(Measurement x) =>
            x.isAvailable ? '${x.value!.toStringAsFixed(1)} ${x.unit}' : 'n/a';
        return SectionCard(
          title: 'Forecast points on the ${state.radiusKm.round()} km circle',
          subtitle:
              'Individual model points for context, not an areal measurement',
          child: !state.nearbyEnabled
              ? Text(
                  'Enable "Show forecast points on the circle" to query them.',
                  style: theme.textTheme.bodySmall)
              : state.samplesLoading
                  ? const SkeletonList(rows: 4)
                  : state.samples.isEmpty
                      ? Text('No sample data available.',
                          style: theme.textTheme.bodySmall)
                      : Column(
                          children: [
                            for (final (i, s) in state.samples.indexed)
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 6),
                                child: Row(
                                  children: [
                                    DirectionIndicator(
                                      bearing: s.waveDirection,
                                      kind: FlowKind.wave,
                                      size: 34,
                                    ),
                                    const SizedBox(width: AppSpacing.md),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            i < _labels.length
                                                ? _labels[i]
                                                : 'Point ${i + 1}',
                                            style: theme.textTheme.labelLarge,
                                          ),
                                          Text(
                                            Formatters.coordinates(
                                                s.gridPoint.latitude,
                                                s.gridPoint.longitude),
                                            style: theme.textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                    Expanded(
                                      flex: 2,
                                      child: Text(
                                        'Wave ${m(s.waveHeight)} ${describeBearing(s.waveDirection)}\n'
                                        'Wind ${m(s.windSpeed)} · Current ${m(s.currentVelocity)}',
                                        style: theme.textTheme.bodySmall,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
        );
      },
    );
  }
}
