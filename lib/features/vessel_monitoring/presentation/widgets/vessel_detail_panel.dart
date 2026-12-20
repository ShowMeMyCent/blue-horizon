import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/status_style.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/key_value_row.dart';
import '../../../../core/widgets/now_builder.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../shared/models/vessel.dart';
import '../../../../shared/models/vessel_status.dart';
import '../../../marine_weather/presentation/widgets/marine_conditions_panel.dart';
import '../../../marine_weather/presentation/widgets/radius_control.dart';
import '../../domain/link_quality.dart';
import '../bloc/vessel_bloc.dart';

/// Details of the selected vessel: identity, position, communication,
/// battery and marine conditions within the search radius.
class VesselDetailPanel extends StatelessWidget {
  const VesselDetailPanel({super.key, this.onClose, this.scrollController});

  final VoidCallback? onClose;
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) {
    return BlocSelector<VesselBloc, VesselState, TrackedVessel?>(
      selector: (s) => s.selected,
      builder: (context, vessel) {
        if (vessel == null) return const SizedBox.shrink();
        return NowBuilder(
          builder: (context, now) => ListView(
            controller: scrollController,
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              _Header(vessel: vessel, onClose: onClose),
              if (vessel.status == VesselStatus.emergency) ...[
                const SizedBox(height: AppSpacing.md),
                _EmergencyCallout(vessel: vessel),
              ],
              const SizedBox(height: AppSpacing.lg),
              _Section(
                title: 'Position',
                children: _positionRows(vessel, now),
              ),
              _Section(
                title: 'Communication',
                children: _communicationRows(vessel),
              ),
              _Section(
                title: 'Vessel',
                children: [
                  KeyValueRow(
                      label: 'Registration',
                      value: vessel.vessel.registrationNumber),
                  KeyValueRow(
                      label: 'Home port', value: vessel.vessel.homePort),
                  KeyValueRow(label: 'Owner', value: vessel.vessel.ownerName),
                ],
              ),
              if (vessel.position != null) ...[
                const RadiusControl(),
                const Divider(height: AppSpacing.xl),
                const MarineConditionsPanel(),
              ],
              const SizedBox(height: AppSpacing.lg),
              OutlinedButton.icon(
                onPressed: () => context.push(Routes.vesselHistory(vessel.id)),
                icon: const Icon(Icons.timeline, size: 18),
                label: const Text('Open vessel history'),
              ),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _positionRows(TrackedVessel v, DateTime now) {
    final t = v.latest;
    if (t == null) {
      return const [
        KeyValueRow(label: 'Last known', value: 'No telemetry received yet'),
      ];
    }
    final due = v.nextReportDueAt;
    final overdue = due != null && now.isAfter(due);
    return [
      KeyValueRow(
        label: 'Coordinates',
        value: Formatters.coordinates(t.latitude, t.longitude),
      ),
      KeyValueRow(
        label: 'Last telemetry',
        value: '${Formatters.dateTime(t.receivedAt)}\n'
            '${Formatters.relative(t.receivedAt, now: now)}',
      ),
      KeyValueRow(
          label: 'GPS fix time',
          value: Formatters.dateTime(t.timestamp, seconds: true)),
      if (due != null)
        KeyValueRow(
          label: 'Next report',
          value: overdue
              ? 'Overdue by ${Formatters.duration(now.difference(due))}'
              : 'Expected by ${Formatters.time(due)}',
          valueColor: overdue ? v.status.textColor : null,
        ),
    ];
  }

  List<Widget> _communicationRows(TrackedVessel v) {
    final t = v.latest;
    if (t == null) return const [];
    String q(Quality? quality) => quality == null ? '' : ' · ${quality.label}';
    return [
      KeyValueRow(
        label: 'LoRa RSSI',
        value: t.rssi == null
            ? 'n/a'
            : '${t.rssi} dBm${q(LinkQuality.rssi(t.rssi))}',
      ),
      KeyValueRow(
        label: 'LoRa SNR',
        value: t.snr == null
            ? 'n/a'
            : '${t.snr!.toStringAsFixed(1)} dB${q(LinkQuality.snr(t.snr))}',
      ),
      KeyValueRow(
        label: 'Battery',
        value: t.batteryVoltage == null
            ? 'n/a'
            : '${t.batteryVoltage!.toStringAsFixed(2)} V'
                '${q(LinkQuality.battery(t.batteryVoltage))}',
        valueColor: LinkQuality.battery(t.batteryVoltage) == Quality.poor
            ? AppColors.warningText
            : null,
      ),
      KeyValueRow(label: 'Last packet', value: t.messageType.label),
      if (t.satellites != null)
        KeyValueRow(label: 'GPS satellites', value: '${t.satellites}'),
      if (t.altitudeM != null)
        KeyValueRow(
          label: 'GPS altitude',
          value: '${t.altitudeM!.toStringAsFixed(1)} m',
        ),
      KeyValueRow(label: 'Ground station', value: t.groundStationId ?? '—'),
      KeyValueRow(label: 'Message ID', value: t.messageId),
    ];
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.vessel, this.onClose});

  final TrackedVessel vessel;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(vessel.name, style: theme.textTheme.titleLarge),
              const SizedBox(height: 2),
              Text(vessel.id, style: theme.textTheme.bodySmall),
              const SizedBox(height: AppSpacing.sm),
              VesselStatusBadge(vessel.status),
            ],
          ),
        ),
        if (onClose != null)
          IconButton(
            tooltip: 'Close',
            onPressed: onClose,
            icon: const Icon(Icons.close),
          ),
      ],
    );
  }
}

class _EmergencyCallout extends StatelessWidget {
  const _EmergencyCallout({required this.vessel});

  final TrackedVessel vessel;

  @override
  Widget build(BuildContext context) {
    final id = vessel.activeEmergencyId;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.emergencySoft,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(color: AppColors.emergency),
      ),
      child: Row(
        children: [
          const Icon(Icons.sos_rounded, color: AppColors.emergency),
          const SizedBox(width: AppSpacing.sm),
          const Expanded(
            child: Text(
              'Active SOS. Status stays EMERGENCY until an operator '
              'resolves it.',
              style: TextStyle(
                color: AppColors.emergency,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (id != null)
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.emergency,
              ),
              onPressed: () => context.push(Routes.emergencyDetail(id)),
              child: const Text('Open'),
            ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: AppSpacing.xs),
          ...children,
          const SizedBox(height: AppSpacing.sm),
          const Divider(),
        ],
      ),
    );
  }
}
