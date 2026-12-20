import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/routing/routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/geo.dart';
import '../../../../core/widgets/key_value_row.dart';
import '../../../../core/widgets/now_builder.dart';
import '../../../../core/widgets/page_body.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../shared/models/emergency_event.dart';
import '../../../../shared/models/vessel.dart';
import '../../../marine_weather/domain/marine_conditions.dart';
import '../../../marine_weather/presentation/bloc/marine_weather_bloc.dart';
import '../../../marine_weather/presentation/widgets/marine_conditions_panel.dart';
import '../../../vessel_monitoring/domain/link_quality.dart';
import '../../../vessel_monitoring/presentation/bloc/vessel_bloc.dart';
import '../../../vessel_monitoring/presentation/widgets/map/map_geojson.dart';
import '../../../vessel_monitoring/presentation/widgets/map/vessel_map.dart';
import '../bloc/emergency_bloc.dart';
import '../widgets/emergency_actions_bar.dart';
import '../widgets/emergency_list_tile.dart';
import '../widgets/emergency_timeline.dart';

class EmergencyDetailPage extends StatelessWidget {
  const EmergencyDetailPage({super.key, required this.emergencyId});

  final String emergencyId;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<EmergencyBloc, EmergencyState>(
      buildWhen: (a, b) =>
          a.events[emergencyId] != b.events[emergencyId] ||
          a.loadStatus != b.loadStatus,
      builder: (context, state) {
        final event = state.events[emergencyId];
        if (event == null) {
          return switch (state.loadStatus) {
            EmergencyLoadStatus.ready => EmptyState(
                icon: Icons.search_off,
                title: 'Emergency $emergencyId not found',
                action: TextButton(
                  onPressed: () => context.go(Routes.emergency),
                  child: const Text('Back to Emergency Center'),
                ),
              ),
            EmergencyLoadStatus.failure => ErrorState(
                message: state.error ?? 'Could not load the emergency.',
                onRetry: () => context
                    .read<EmergencyBloc>()
                    .add(const EmergencyMonitoringStarted()),
              ),
            _ => const Padding(
                padding: EdgeInsets.all(AppSpacing.xl),
                child: SkeletonList(rows: 6),
              ),
          };
        }
        return BlocProvider(
          // Page-scoped forecast at the last known position.
          create: (_) => MarineWeatherBloc(
            repository: sl<MarineWeatherRepository>(),
            nearbySamples: false,
          )..add(MarineWeatherTargetChanged(
              targetId: event.id,
              position: event.lastKnownPosition,
            )),
          child: _DetailView(event: event),
        );
      },
    );
  }
}

class _DetailView extends StatelessWidget {
  const _DetailView({required this.event});

  final EmergencyEvent event;

  @override
  Widget build(BuildContext context) {
    final vessel = context.select<VesselBloc, TrackedVessel?>(
        (b) => b.state.vessels[event.deviceId]);
    final previous = context.select<EmergencyBloc, List<EmergencyEvent>>((b) =>
        b.state.events.values
            .where((e) => e.deviceId == event.deviceId && e.id != event.id)
            .toList()
          ..sort((a, b) => b.receivedAt.compareTo(a.receivedAt)));

    return BlocListener<EmergencyBloc, EmergencyState>(
      listenWhen: (a, b) =>
          a.events[event.id]?.lastKnownPosition !=
          b.events[event.id]?.lastKnownPosition,
      listener: (context, state) {
        final pos = state.events[event.id]?.lastKnownPosition;
        if (pos != null) {
          context.read<MarineWeatherBloc>().add(
              MarineWeatherTargetChanged(targetId: event.id, position: pos));
        }
      },
      child: NowBuilder(
        builder: (context, now) => PageBody(
          title: '${event.vesselName} · ${event.id}',
          subtitle:
              'SOS received ${Formatters.dateTime(event.receivedAt, seconds: true)}'
              ' · ${Formatters.relative(event.receivedAt, now: now)}',
          actions: [EmergencyStatusBadge(event.status)],
          children: [
            SectionCard(
              title: 'Operator workflow',
              borderColor: event.isOpen ? AppColors.emergency : null,
              color: event.status == EmergencyStatus.active
                  ? AppColors.emergencySoft
                  : null,
              child: EmergencyActionsBar(event: event),
            ),
            const SizedBox(height: AppSpacing.lg),
            ResponsiveRow(
              flex: const [3, 2],
              children: [
                _MapCard(event: event, vessel: vessel),
                _FactsCard(event: event),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            ResponsiveRow(
              flex: const [2, 3],
              children: [
                const SectionCard(child: MarineConditionsPanel()),
                SectionCard(
                  title: 'Event timeline',
                  subtitle: 'All actions are recorded with operator identity',
                  child: EmergencyTimeline(actions: event.actions),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            SectionCard(
              title: 'Emergency history for ${event.vesselName}',
              child: previous.isEmpty
                  ? Text('No other emergencies on record for this vessel.',
                      style: Theme.of(context).textTheme.bodySmall)
                  : Column(
                      children: [
                        for (final e in previous)
                          EmergencyListTile(
                            event: e,
                            now: now,
                            onTap: () =>
                                context.push(Routes.emergencyDetail(e.id)),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapCard extends StatelessWidget {
  const _MapCard({required this.event, required this.vessel});

  final EmergencyEvent event;
  final TrackedVessel? vessel;

  @override
  Widget build(BuildContext context) {
    final radius =
        context.select<MarineWeatherBloc, double>((b) => b.state.radiusKm);
    final conditions = context.select<MarineWeatherBloc, MarineConditions?>(
        (b) => b.state.conditions);
    final drift = Geo.distanceKm(event.sosPosition, event.lastKnownPosition);
    return SectionCard(
      title: 'Position',
      subtitle: drift < 0.05
          ? 'Last known position'
          : 'Line: drift since first SOS (${drift.toStringAsFixed(1)} km)',
      child: SizedBox(
        height: 360,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          child: VesselMap(
            vessels: [if (vessel != null) vessel!],
            selectedId: event.isOpen ? event.deviceId : null,
            radiusKm: event.isOpen ? radius : null,
            focus: event.lastKnownPosition,
            weather: [
              if (conditions != null)
                WeatherPoint(event.lastKnownPosition, conditions),
            ],
            track: drift < 0.05
                ? const []
                : [event.sosPosition, event.lastKnownPosition],
          ),
        ),
      ),
    );
  }
}

class _FactsCard extends StatelessWidget {
  const _FactsCard({required this.event});

  final EmergencyEvent event;

  @override
  Widget build(BuildContext context) {
    String q(Quality? quality) => quality == null ? '' : ' · ${quality.label}';
    return SectionCard(
      title: 'SOS details',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KeyValueRow(label: 'Vessel ID', value: event.deviceId),
          KeyValueRow(
            label: 'SOS timestamp',
            value:
                '${Formatters.dateTime(event.sosTimestamp, seconds: true)} (device)',
          ),
          KeyValueRow(
            label: 'Received',
            value: Formatters.dateTime(event.receivedAt, seconds: true),
          ),
          KeyValueRow(
            label: 'SOS coordinates',
            value: Formatters.coordinates(
                event.sosPosition.latitude, event.sosPosition.longitude),
          ),
          KeyValueRow(
            label: 'Last known position',
            value: Formatters.coordinates(event.lastKnownPosition.latitude,
                event.lastKnownPosition.longitude),
            valueColor: event.isOpen ? AppColors.emergency : null,
          ),
          KeyValueRow(
            label: 'Last packet',
            value: Formatters.dateTime(event.lastPacketAt, seconds: true),
          ),
          KeyValueRow(label: 'SOS packets', value: '${event.packetCount}'),
          const Divider(height: AppSpacing.xl),
          KeyValueRow(
            label: 'LoRa RSSI',
            value: event.lastRssi == null
                ? 'n/a'
                : '${event.lastRssi} dBm${q(LinkQuality.rssi(event.lastRssi))}',
          ),
          KeyValueRow(
            label: 'LoRa SNR',
            value: event.lastSnr == null
                ? 'n/a'
                : '${event.lastSnr!.toStringAsFixed(1)} dB'
                    '${q(LinkQuality.snr(event.lastSnr))}',
          ),
          KeyValueRow(
            label: 'Battery',
            value: event.lastBatteryVoltage == null
                ? 'n/a'
                : '${event.lastBatteryVoltage!.toStringAsFixed(2)} V'
                    '${q(LinkQuality.battery(event.lastBatteryVoltage))}',
          ),
          KeyValueRow(
              label: 'Ground station', value: event.groundStationId ?? '—'),
        ],
      ),
    );
  }
}
