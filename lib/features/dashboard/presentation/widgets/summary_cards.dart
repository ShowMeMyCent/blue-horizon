import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/state_views.dart';
import '../bloc/dashboard_bloc.dart';

class SummaryCards extends StatelessWidget {
  const SummaryCards({super.key, this.onEmergencyTap});

  final VoidCallback? onEmergencyTap;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<DashboardBloc, DashboardState>(
      builder: (context, state) {
        final s = state.summary;
        final loading = state.status == DashboardStatus.loading;
        final cards = [
          StatCard(
            label: 'Registered vessels',
            value: '${s.total}',
            icon: Icons.directions_boat_outlined,
            color: AppColors.primary,
            footnote: 'With LoRa transmitter',
            loading: loading,
          ),
          StatCard(
            label: 'Active vessels',
            value: '${s.normal}',
            icon: Icons.sensors_rounded,
            color: AppColors.success,
            footnote: s.stale == 0
                ? 'Reporting on schedule'
                : '${s.stale} with stale position',
            loading: loading,
          ),
          StatCard(
            label: 'Offline vessels',
            value: '${s.offline}',
            icon: Icons.portable_wifi_off_rounded,
            color: AppColors.offline,
            footnote: 'Communication failure presumed',
            loading: loading,
          ),
          StatCard(
            label: 'Active emergency alerts',
            value: '${s.emergency}',
            icon: Icons.sos_rounded,
            color: AppColors.emergency,
            footnote: s.emergency == 0 ? 'No open SOS' : 'Requires attention',
            emphasized: s.emergency > 0,
            onTap: onEmergencyTap,
            loading: loading,
          ),
        ];
        return LayoutBuilder(builder: (context, c) {
          final columns = c.maxWidth >= 900 ? 4 : 2;
          final width = (c.maxWidth - AppSpacing.md * (columns - 1)) / columns;
          return Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.md,
            children: [
              // Emergency first on small screens so it is seen first.
              for (final card
                  in columns == 2 ? [cards[3], ...cards.take(3)] : cards)
                SizedBox(width: width, child: card),
            ],
          );
        });
      },
    );
  }
}

class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.footnote,
    this.emphasized = false,
    this.loading = false,
    this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final String? footnote;
  final bool emphasized;
  final bool loading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fg = emphasized ? Colors.white : AppColors.textPrimary;
    return Material(
      color: emphasized ? AppColors.emergency : AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radius),
        side: BorderSide(
            color: emphasized ? AppColors.emergency : AppColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: emphasized ? Colors.white : null,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: emphasized
                          ? Colors.white.withOpacity(0.18)
                          : color.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(icon,
                        size: 18, color: emphasized ? Colors.white : color),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              if (loading)
                const SkeletonBox(width: 48, height: 30)
              else
                Text(
                  value,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
              if (footnote != null) ...[
                const SizedBox(height: 2),
                Text(
                  footnote!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: emphasized ? Colors.white.withOpacity(0.9) : null,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
