import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/connection/connection_bloc.dart';
import '../../../../core/connection/connection_status_chip.dart';
import '../../../../core/realtime/realtime_gateway.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/now_builder.dart';
import '../../../../core/widgets/section_card.dart';
import '../bloc/dashboard_bloc.dart';

/// Backend link, Ground Stations and fleet reporting health.
class SystemStatusCard extends StatelessWidget {
  const SystemStatusCard({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ConnectionBloc, SystemConnectionState>(
      builder: (context, conn) {
        final summary =
            context.select<DashboardBloc, FleetSummary>((b) => b.state.summary);
        final reporting = summary.normal + summary.emergency;
        return SectionCard(
          title: 'System communication',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.circle, size: 10, color: conn.health.color),
              const SizedBox(width: 4),
              Text(conn.health.label,
                  style: Theme.of(context).textTheme.labelLarge),
            ],
          ),
          child: NowBuilder(
            builder: (context, now) => Column(
              children: [
                _Line(
                  icon: Icons.cloud_outlined,
                  label: 'Backend realtime link',
                  value: conn.link.label,
                  ok: conn.link == RealtimeLinkState.connected,
                ),
                for (final s in conn.groundStations)
                  _Line(
                    icon: Icons.cell_tower_rounded,
                    label: s.name,
                    value: !s.online
                        ? 'Offline'
                        : s.lastSeenAt == null
                            ? 'Online'
                            : 'Seen ${Formatters.relative(s.lastSeenAt!, now: now)}',
                    ok: s.online,
                  ),
                _Line(
                  icon: Icons.sailing_outlined,
                  label: 'Vessels reporting',
                  value: '$reporting of ${summary.total}',
                  ok: summary.offline == 0 && summary.stale == 0,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({
    required this.icon,
    required this.label,
    required this.value,
    required this.ok,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool ok;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.textSecondary),
          const SizedBox(width: 10),
          Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
          Text(
            value,
            style: theme.textTheme.bodySmall?.copyWith(
              color: ok ? AppColors.success : AppColors.warningText,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
