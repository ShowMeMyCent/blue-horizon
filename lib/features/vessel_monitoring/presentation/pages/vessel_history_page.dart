import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/page_body.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../shared/models/telemetry.dart';
import '../../../../shared/models/vessel.dart';
import '../../../../shared/widgets/charts.dart';
import '../../domain/vessel_repository.dart';
import '../bloc/vessel_bloc.dart';
import '../bloc/vessel_history_bloc.dart';
import '../widgets/map/vessel_map.dart';

class VesselHistoryPage extends StatelessWidget {
  const VesselHistoryPage({super.key, required this.deviceId});

  final String deviceId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => VesselHistoryBloc(
        repository: sl<VesselRepository>(),
        deviceId: deviceId,
      )..add(const VesselHistoryRequested(Duration(days: 1))),
      child: _HistoryView(deviceId: deviceId),
    );
  }
}

class _HistoryView extends StatelessWidget {
  const _HistoryView({required this.deviceId});

  final String deviceId;

  static const _windows = {
    '24 h': Duration(days: 1),
    '3 days': Duration(days: 3),
    '7 days': Duration(days: 7),
  };

  @override
  Widget build(BuildContext context) {
    final vessel = context
        .select<VesselBloc, TrackedVessel?>((b) => b.state.vessels[deviceId]);
    return BlocBuilder<VesselHistoryBloc, VesselHistoryState>(
      builder: (context, state) {
        final packets = state.packets;
        return PageBody(
          title: vessel == null ? deviceId : '${vessel.name} — history',
          subtitle: '$deviceId · ${packets.length} packets in window',
          actions: [
            if (vessel != null) VesselStatusBadge(vessel.status),
            SegmentedButton<Duration>(
              showSelectedIcon: false,
              segments: [
                for (final e in _windows.entries)
                  ButtonSegment(value: e.value, label: Text(e.key)),
              ],
              selected: {state.window},
              onSelectionChanged: (s) => context
                  .read<VesselHistoryBloc>()
                  .add(VesselHistoryRequested(s.first)),
            ),
          ],
          children: switch (state.status) {
            HistoryStatus.failure => [
                ErrorState(
                  message: state.error ?? 'Could not load history.',
                  onRetry: () => context
                      .read<VesselHistoryBloc>()
                      .add(VesselHistoryRequested(state.window)),
                ),
              ],
            HistoryStatus.loading when packets.isEmpty => const [
                SectionCard(child: SkeletonList(rows: 6)),
              ],
            _ when packets.isEmpty => const [
                EmptyState(
                  icon: Icons.history_toggle_off,
                  title: 'No packets in this window',
                ),
              ],
            _ => [
                if (state.status == HistoryStatus.loading)
                  const LinearProgressIndicator(minHeight: 2),
                SectionCard(
                  title: 'Track',
                  subtitle: 'Reported positions, oldest to newest',
                  child: SizedBox(
                    height: 340,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                      child: VesselMap(
                        vessels: [if (vessel != null) vessel],
                        track: packets.map((p) => p.position).toList(),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                ResponsiveRow(children: [
                  SectionCard(
                    title: 'Battery voltage',
                    subtitle: 'Dashed line: 3.6 V low threshold',
                    child: TimeSeriesChart(
                      unit: 'V',
                      decimals: 2,
                      threshold: 3.6,
                      points: _series(packets, (t) => t.batteryVoltage),
                    ),
                  ),
                  SectionCard(
                    title: 'LoRa RSSI',
                    child: TimeSeriesChart(
                      unit: 'dBm',
                      decimals: 0,
                      points: _series(packets, (t) => t.rssi?.toDouble()),
                    ),
                  ),
                  SectionCard(
                    title: 'LoRa SNR',
                    child: TimeSeriesChart(
                      unit: 'dB',
                      points: _series(packets, (t) => t.snr),
                    ),
                  ),
                ]),
                const SizedBox(height: AppSpacing.lg),
                SectionCard(
                  title: 'Telemetry log',
                  padding: EdgeInsets.zero,
                  child: _TelemetryTable(packets: packets.reversed.toList()),
                ),
              ],
          },
        );
      },
    );
  }

  static List<TimePoint> _series(
    List<Telemetry> packets,
    double? Function(Telemetry) pick,
  ) =>
      [
        for (final p in packets)
          if (pick(p) != null) TimePoint(p.receivedAt, pick(p)!),
      ];
}

class _TelemetryTable extends StatelessWidget {
  const _TelemetryTable({required this.packets});

  final List<Telemetry> packets;

  @override
  Widget build(BuildContext context) {
    final rows = packets.take(200).toList();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingTextStyle: Theme.of(context).textTheme.labelMedium,
        columns: const [
          DataColumn(label: Text('Received')),
          DataColumn(label: Text('Type')),
          DataColumn(label: Text('Position')),
          DataColumn(label: Text('Battery'), numeric: true),
          DataColumn(label: Text('RSSI'), numeric: true),
          DataColumn(label: Text('SNR'), numeric: true),
          DataColumn(label: Text('Station')),
        ],
        rows: [
          for (final p in rows)
            DataRow(cells: [
              DataCell(Text(Formatters.dateTime(p.receivedAt))),
              DataCell(Text(
                p.messageType.label,
                style: TextStyle(
                  color: p.isSos ? AppColors.emergency : null,
                  fontWeight: p.isSos ? FontWeight.w700 : null,
                ),
              )),
              DataCell(Text(Formatters.coordinates(p.latitude, p.longitude))),
              DataCell(Text(p.batteryVoltage == null
                  ? '—'
                  : '${p.batteryVoltage!.toStringAsFixed(2)} V')),
              DataCell(Text(p.rssi == null ? '—' : '${p.rssi} dBm')),
              DataCell(Text(p.snr == null ? '—' : '${p.snr} dB')),
              DataCell(Text(p.groundStationId ?? '—')),
            ]),
        ],
      ),
    );
  }
}
