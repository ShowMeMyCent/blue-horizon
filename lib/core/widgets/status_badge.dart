import 'package:flutter/material.dart';

import '../../shared/models/emergency_event.dart';
import '../../shared/models/vessel_status.dart';
import '../theme/status_style.dart';

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.icon,
    required this.foreground,
    required this.background,
    this.compact = false,
  });

  final String label;
  final IconData icon;
  final Color foreground;
  final Color background;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 8,
        vertical: compact ? 2 : 4,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: compact ? 12 : 14, color: foreground),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2,
                ),
          ),
        ],
      ),
    );
  }
}

class VesselStatusBadge extends StatelessWidget {
  const VesselStatusBadge(this.status, {super.key, this.compact = false});

  final VesselStatus status;
  final bool compact;

  @override
  Widget build(BuildContext context) => _Pill(
        label: status.label.toUpperCase(),
        icon: status.icon,
        foreground: status.textColor,
        background: status.softColor,
        compact: compact,
      );
}

class EmergencyStatusBadge extends StatelessWidget {
  const EmergencyStatusBadge(this.status, {super.key});

  final EmergencyStatus status;

  @override
  Widget build(BuildContext context) => _Pill(
        label: status.label.toUpperCase(),
        icon: switch (status) {
          EmergencyStatus.active => Icons.sos_rounded,
          EmergencyStatus.acknowledged => Icons.visibility_outlined,
          EmergencyStatus.handling => Icons.support_outlined,
          EmergencyStatus.resolved => Icons.check_circle_outline,
        },
        foreground: status.color,
        background: status.softColor,
      );
}
