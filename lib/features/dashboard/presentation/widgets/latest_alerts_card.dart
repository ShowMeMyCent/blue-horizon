import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/now_builder.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../emergency/presentation/bloc/emergency_bloc.dart';
import '../../../emergency/presentation/widgets/emergency_list_tile.dart';

/// Open emergencies first, then the most recent resolved ones.
class LatestAlertsCard extends StatelessWidget {
  const LatestAlertsCard({super.key, this.limit = 4});

  final int limit;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<EmergencyBloc, EmergencyState>(
      buildWhen: (a, b) => a.events != b.events || a.loadStatus != b.loadStatus,
      builder: (context, state) {
        final items = [...state.open, ...state.history].take(limit).toList();
        final hasOpen = state.open.isNotEmpty;
        return SectionCard(
          title: 'Latest emergency alerts',
          borderColor: hasOpen ? AppColors.emergency : null,
          trailing: TextButton(
            onPressed: () => context.go(Routes.emergency),
            child: const Text('Emergency Center'),
          ),
          child: switch (state.loadStatus) {
            EmergencyLoadStatus.initial ||
            EmergencyLoadStatus.loading =>
              const SkeletonList(rows: 3),
            EmergencyLoadStatus.failure => ErrorState(
                message: state.error ?? 'Could not load emergencies.',
                onRetry: () => context
                    .read<EmergencyBloc>()
                    .add(const EmergencyMonitoringStarted()),
              ),
            EmergencyLoadStatus.ready when items.isEmpty => const EmptyState(
                icon: Icons.verified_outlined,
                title: 'No emergencies in the last 30 days',
              ),
            EmergencyLoadStatus.ready => NowBuilder(
                builder: (context, now) => Column(
                  children: [
                    for (final e in items)
                      EmergencyListTile(
                        event: e,
                        now: now,
                        onTap: () => context.push(Routes.emergencyDetail(e.id)),
                      ),
                  ],
                ),
              ),
          },
        );
      },
    );
  }
}
