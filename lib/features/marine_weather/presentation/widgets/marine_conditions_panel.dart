import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/state_views.dart';
import '../../domain/marine_conditions.dart';
import '../bloc/marine_weather_bloc.dart';
import 'direction_indicator.dart';

/// Forecast conditions at the target position with directional indicators.
/// Reads the nearest [MarineWeatherBloc].
class MarineConditionsPanel extends StatelessWidget {
  const MarineConditionsPanel({super.key, this.showRefresh = true});

  final bool showRefresh;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MarineWeatherBloc, MarineWeatherState>(
      buildWhen: (a, b) =>
          a.status != b.status ||
          a.conditions != b.conditions ||
          a.error != b.error,
      builder: (context, state) {
        final theme = Theme.of(context);
        final conditions = state.conditions;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Marine conditions (forecast)',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                if (state.status == WeatherStatus.loading)
                  const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else if (showRefresh && state.target != null)
                  IconButton(
                    tooltip: 'Refresh forecast',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => context
                        .read<MarineWeatherBloc>()
                        .add(const MarineWeatherRefreshRequested()),
                    icon: const Icon(Icons.refresh, size: 18),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            if (state.error != null)
              _Notice(
                icon: Icons.cloud_off_outlined,
                text: conditions == null
                    ? state.error!
                    : '${state.error} Showing the last successful forecast.',
              ),
            if (conditions == null && state.status == WeatherStatus.loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: SkeletonList(rows: 3),
              )
            else if (conditions == null && state.error == null)
              Text(
                'Select a vessel to load the forecast for its position.',
                style: theme.textTheme.bodySmall,
              )
            else if (conditions != null) ...[
              if (!conditions.hasAnyData)
                const _Notice(
                  icon: Icons.info_outline,
                  text: 'The provider returned no marine variables for this '
                      'location.',
                ),
              _FlowRow(
                kind: FlowKind.wind,
                bearing: conditions.windDirection,
                values: [
                  ('Speed', conditions.windSpeed),
                  ('Gust', conditions.windGust),
                ],
              ),
              _FlowRow(
                kind: FlowKind.wave,
                bearing: conditions.waveDirection,
                values: [
                  ('Height', conditions.waveHeight),
                  ('Period', conditions.wavePeriod),
                ],
              ),
              _FlowRow(
                kind: FlowKind.current,
                bearing: conditions.currentDirection,
                values: [('Velocity', conditions.currentVelocity)],
              ),
              const SizedBox(height: AppSpacing.sm),
              _Provenance(conditions: conditions, state: state),
            ],
          ],
        );
      },
    );
  }
}

class _FlowRow extends StatelessWidget {
  const _FlowRow({
    required this.kind,
    required this.bearing,
    required this.values,
  });

  final FlowKind kind;
  final Bearing bearing;
  final List<(String, Measurement)> values;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          DirectionIndicator(bearing: bearing, kind: kind),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: kind.color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(kind.label, style: theme.textTheme.labelLarge),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        describeBearing(bearing),
                        style: theme.textTheme.bodySmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: AppSpacing.lg,
                  runSpacing: 2,
                  children: [
                    for (final (label, m) in values)
                      Text.rich(
                        TextSpan(children: [
                          TextSpan(
                            text: '$label ',
                            style: theme.textTheme.bodySmall,
                          ),
                          TextSpan(
                            text: m.isAvailable
                                ? '${m.value!.toStringAsFixed(1)} ${m.unit}'
                                : 'n/a',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: m.isAvailable
                                  ? AppColors.textPrimary
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ]),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Provenance extends StatelessWidget {
  const _Provenance({required this.conditions, required this.state});

  final MarineConditions conditions;
  final MarineWeatherState state;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall;
    final grid = conditions.gridPoint;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Source: ${conditions.source}', style: style),
          Text(
            'Forecast valid for: ${Formatters.dateTime(conditions.validAt)}',
            style: style,
          ),
          if (state.lastSuccessfulUpdate != null)
            Text(
              'Last successful update: '
              '${Formatters.time(state.lastSuccessfulUpdate!)}',
              style: style,
            ),
          Text(
            'Model grid point: '
            '${Formatters.coordinates(grid.latitude, grid.longitude)}',
            style: style,
          ),
          const SizedBox(height: 6),
          Text(
            'Model forecast data for the vessel coordinate — not onboard '
            'sensor measurements. The search radius is geographic context '
            'only; conditions may differ elsewhere within the circle.',
            style: style?.copyWith(fontStyle: FontStyle.italic),
          ),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.offlineSoft,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: AppColors.textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}
