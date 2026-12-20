import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_constants.dart';
import '../bloc/marine_weather_bloc.dart';

/// Search-radius slider. Commits on release to avoid a request per tick.
class RadiusControl extends StatefulWidget {
  const RadiusControl({super.key});

  @override
  State<RadiusControl> createState() => _RadiusControlState();
}

class _RadiusControlState extends State<RadiusControl> {
  double? _dragValue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BlocBuilder<MarineWeatherBloc, MarineWeatherState>(
      buildWhen: (a, b) =>
          a.radiusKm != b.radiusKm || a.nearbyEnabled != b.nearbyEnabled,
      builder: (context, state) {
        final value = _dragValue ?? state.radiusKm;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child:
                      Text('Search radius', style: theme.textTheme.titleSmall),
                ),
                Text(
                  '${value.round()} km',
                  style: theme.textTheme.titleSmall
                      ?.copyWith(color: theme.colorScheme.primary),
                ),
              ],
            ),
            Slider(
              value: value,
              min: AppConstants.minSearchRadiusKm,
              max: AppConstants.maxSearchRadiusKm,
              divisions: (AppConstants.maxSearchRadiusKm -
                      AppConstants.minSearchRadiusKm)
                  .round(),
              label: '${value.round()} km',
              onChanged: (v) => setState(() => _dragValue = v),
              onChangeEnd: (v) {
                setState(() => _dragValue = null);
                context
                    .read<MarineWeatherBloc>()
                    .add(MarineWeatherRadiusChanged(v.roundToDouble()));
              },
            ),
            SwitchListTile.adaptive(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: const Text('Show forecast points on the circle'),
              subtitle: const Text('Queries 4 extra model points (N, E, S, W)'),
              value: state.nearbyEnabled,
              onChanged: (v) => context
                  .read<MarineWeatherBloc>()
                  .add(MarineWeatherNearbyToggled(v)),
            ),
          ],
        );
      },
    );
  }
}
