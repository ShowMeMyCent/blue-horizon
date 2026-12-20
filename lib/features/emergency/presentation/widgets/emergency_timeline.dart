import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/models/emergency_event.dart';

/// Audit trail of an emergency, newest first.
class EmergencyTimeline extends StatelessWidget {
  const EmergencyTimeline({super.key, required this.actions});

  final List<EmergencyAction> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = actions.reversed.toList();
    return Column(
      children: [
        for (final (i, a) in items.indexed)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 24,
                  child: Column(
                    children: [
                      const SizedBox(height: 4),
                      Icon(
                        _icon(a.type),
                        size: 16,
                        color: a.type.isOperatorAction
                            ? AppColors.primary
                            : AppColors.emergency,
                      ),
                      if (i < items.length - 1)
                        const Expanded(
                          child: VerticalDivider(width: 1, thickness: 1),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          a.type.label,
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          [
                            Formatters.dateTime(a.timestamp, seconds: true),
                            if (a.operatorName != null)
                              '${a.operatorName} (${a.operatorId})',
                          ].join(' · '),
                          style: theme.textTheme.bodySmall,
                        ),
                        if (a.note != null) ...[
                          const SizedBox(height: 2),
                          Text('“${a.note}”',
                              style: theme.textTheme.bodyMedium),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  static IconData _icon(EmergencyActionType t) => switch (t) {
        EmergencyActionType.sosReceived => Icons.sos_rounded,
        EmergencyActionType.sosRepeated => Icons.repeat_rounded,
        EmergencyActionType.positionUpdated => Icons.location_on_outlined,
        EmergencyActionType.acknowledged => Icons.visibility_outlined,
        EmergencyActionType.handling => Icons.support_outlined,
        EmergencyActionType.resolved => Icons.check_circle_outline,
      };
}
