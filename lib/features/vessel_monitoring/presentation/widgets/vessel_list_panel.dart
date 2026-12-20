import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/status_style.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/now_builder.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/models/vessel.dart';
import '../../../../shared/models/vessel_status.dart';
import '../bloc/vessel_bloc.dart';

/// Searchable, filterable vessel list. Emergencies are always on top.
class VesselListPanel extends StatelessWidget {
  const VesselListPanel({super.key, this.onVesselTap});

  /// Defaults to selecting the vessel in [VesselBloc].
  final ValueChanged<String>? onVesselTap;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<VesselBloc, VesselState>(
      builder: (context, state) {
        final bloc = context.read<VesselBloc>();
        final visible = state.visible;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.sm),
              child: TextField(
                decoration: const InputDecoration(
                  hintText: 'Search vessel name or ID',
                  prefixIcon: Icon(Icons.search, size: 20),
                ),
                onChanged: (q) => bloc.add(VesselSearchChanged(q)),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Row(
                children: [
                  _FilterChip(
                    label: 'All ${state.vessels.length}',
                    selected: state.statusFilter == null,
                    onTap: () =>
                        bloc.add(const VesselStatusFilterChanged(null)),
                  ),
                  for (final s in VesselStatus.values)
                    _FilterChip(
                      label:
                          '${s.label} ${state.vessels.values.where((v) => v.status == s).length}',
                      color: s.color,
                      selected: state.statusFilter == s,
                      onTap: () => bloc.add(VesselStatusFilterChanged(
                          state.statusFilter == s ? null : s)),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            const Divider(),
            Expanded(
              child: switch (state.loadStatus) {
                VesselLoadStatus.initial ||
                VesselLoadStatus.loading =>
                  const Padding(
                    padding: EdgeInsets.all(AppSpacing.lg),
                    child: SkeletonList(rows: 6),
                  ),
                VesselLoadStatus.failure => ErrorState(
                    message: state.error ?? 'Could not load vessels.',
                    onRetry: () => bloc.add(const VesselMonitoringStarted()),
                  ),
                VesselLoadStatus.ready when visible.isEmpty => const EmptyState(
                    icon: Icons.search_off,
                    title: 'No vessels match',
                    message: 'Adjust the search or status filter.',
                  ),
                VesselLoadStatus.ready => NowBuilder(
                    builder: (context, now) => ListView.separated(
                      itemCount: visible.length,
                      separatorBuilder: (_, __) =>
                          const Divider(indent: AppSpacing.lg),
                      itemBuilder: (context, i) => VesselListTile(
                        vessel: visible[i],
                        now: now,
                        selected: visible[i].id == state.selectedId,
                        onTap: () => onVesselTap != null
                            ? onVesselTap!(visible[i].id)
                            : bloc.add(VesselSelected(visible[i].id)),
                      ),
                    ),
                  ),
              },
            ),
          ],
        );
      },
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.color,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: FilterChip(
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        visualDensity: VisualDensity.compact,
        avatar: color == null
            ? null
            : CircleAvatar(backgroundColor: color, radius: 5),
        onSelected: (_) => onTap(),
      ),
    );
  }
}

class VesselListTile extends StatelessWidget {
  const VesselListTile({
    super.key,
    required this.vessel,
    required this.now,
    required this.onTap,
    this.selected = false,
  });

  final TrackedVessel vessel;
  final DateTime now;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = vessel.status;
    final latest = vessel.latest;
    return Material(
      color: selected
          ? AppColors.primarySoft
          : status == VesselStatus.emergency
              ? AppColors.emergencySoft
              : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg, vertical: AppSpacing.md),
          child: Row(
            children: [
              CircleAvatar(
                radius: 17,
                backgroundColor: status.softColor,
                child: Icon(status.icon, size: 18, color: status.color),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      vessel.name,
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      latest == null
                          ? '${vessel.id} · never reported'
                          : '${vessel.id} · '
                              '${Formatters.relative(latest.receivedAt, now: now)}',
                      style: theme.textTheme.bodySmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Text(
                status.label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: status.textColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
