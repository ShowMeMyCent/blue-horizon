import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/now_builder.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/models/activity_entry.dart';
import '../bloc/dashboard_bloc.dart';

class RecentActivityCard extends StatelessWidget {
  const RecentActivityCard({super.key, this.limit = 8});

  final int limit;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Recent vessel activity',
      subtitle: 'Packets received and operator actions',
      child: BlocBuilder<DashboardBloc, DashboardState>(
        buildWhen: (a, b) =>
            a.activities != b.activities || a.status != b.status,
        builder: (context, state) {
          if (state.status == DashboardStatus.loading) {
            return const SkeletonList(rows: 5);
          }
          if (state.activities.isEmpty) {
            return const EmptyState(
              icon: Icons.inbox_outlined,
              title: 'No activity yet',
            );
          }
          return NowBuilder(
            builder: (context, now) => Column(
              children: [
                for (final a in state.activities.take(limit))
                  _ActivityTile(entry: a, now: now),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ActivityTile extends StatelessWidget {
  const _ActivityTile({required this.entry, required this.now});

  final ActivityEntry entry;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (icon, color) = switch (entry.kind) {
      ActivityKind.gpsReport => (Icons.location_on_outlined, AppColors.primary),
      ActivityKind.sos => (Icons.sos_rounded, AppColors.emergency),
      ActivityKind.emergencyUpdate => (
          Icons.assignment_turned_in_outlined,
          AppColors.emergency
        ),
      ActivityKind.statusChange => (Icons.sync_alt, AppColors.warningText),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          CircleAvatar(
            radius: 15,
            backgroundColor: color.withOpacity(0.1),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.vesselName,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(entry.message, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          Text(
            Formatters.relative(entry.timestamp, now: now),
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
