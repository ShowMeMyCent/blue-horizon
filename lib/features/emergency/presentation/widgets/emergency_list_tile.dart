import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../shared/models/emergency_event.dart';

class EmergencyListTile extends StatelessWidget {
  const EmergencyListTile({
    super.key,
    required this.event,
    required this.now,
    required this.onTap,
  });

  final EmergencyEvent event;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final active = event.status == EmergencyStatus.active;
    final open = event.isOpen;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Material(
        color: open ? AppColors.emergencySoft : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          side: BorderSide(
            color: open ? AppColors.emergency : AppColors.border,
            width: active ? 2 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                Icon(
                  open ? Icons.sos_rounded : Icons.check_circle_outline,
                  color: open ? AppColors.emergency : AppColors.success,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${event.vesselName} · ${event.deviceId}',
                        style: theme.textTheme.bodyMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'SOS ${Formatters.dateTime(event.receivedAt)} · '
                        '${Formatters.relative(event.receivedAt, now: now)}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                EmergencyStatusBadge(event.status),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
