import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/routing/routes.dart';
import '../../../../core/utils/geo.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../../shared/models/vessel.dart';
import '../../../../shared/models/vessel_status.dart';
import '../../../marine_weather/domain/marine_conditions.dart';
import '../../../marine_weather/presentation/bloc/marine_weather_bloc.dart';
import '../../../marine_weather/presentation/widgets/marine_conditions_panel.dart';
import '../../../vessel_monitoring/presentation/bloc/vessel_bloc.dart';

/// Forecast at the most relevant point: the vessel in distress, otherwise
/// the centre of the fleet.
class WeatherHighlightCard extends StatelessWidget {
  const WeatherHighlightCard({super.key});

  static (String, String, GeoPoint)? _target(
      Map<String, TrackedVessel> vessels) {
    final emergency = vessels.values
        .where((v) => v.status == VesselStatus.emergency && v.position != null)
        .firstOrNull;
    if (emergency != null) {
      return (emergency.id, 'At ${emergency.name} (SOS)', emergency.position!);
    }
    final positions = vessels.values.map((v) => v.position).nonNulls.toList();
    if (positions.isEmpty) return null;
    final lat = positions.map((p) => p.latitude).reduce((a, b) => a + b) /
        positions.length;
    final lon = positions.map((p) => p.longitude).reduce((a, b) => a + b) /
        positions.length;
    return (
      'fleet-centre',
      'Fishing grounds (fleet centre)',
      GeoPoint(lat, lon)
    );
  }

  @override
  Widget build(BuildContext context) {
    MarineWeatherEvent? request((String, String, GeoPoint)? t) => t == null
        ? null
        : MarineWeatherTargetChanged(targetId: t.$1, position: t.$3);
    return BlocProvider(
      create: (context) {
        final bloc = MarineWeatherBloc(
          repository: sl<MarineWeatherRepository>(),
          nearbySamples: false,
        );
        final initial =
            request(_target(context.read<VesselBloc>().state.vessels));
        if (initial != null) bloc.add(initial);
        return bloc;
      },
      child: BlocConsumer<VesselBloc, VesselState>(
        listenWhen: (a, b) => _target(a.vessels) != _target(b.vessels),
        listener: (context, state) {
          final next = request(_target(state.vessels));
          if (next != null) context.read<MarineWeatherBloc>().add(next);
        },
        buildWhen: (a, b) => _target(a.vessels)?.$2 != _target(b.vessels)?.$2,
        builder: (context, state) {
          final target = _target(state.vessels);
          return SectionCard(
            title: 'Marine weather',
            subtitle: target?.$2 ?? 'Waiting for vessel positions',
            trailing: TextButton(
              onPressed: () => context.go(Routes.weather),
              child: const Text('Details'),
            ),
            child: const MarineConditionsPanel(showRefresh: false),
          );
        },
      ),
    );
  }
}
