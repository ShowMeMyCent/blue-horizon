import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/status_style.dart';
import '../../../../../shared/models/vessel_status.dart';

class MapLegend extends StatelessWidget {
  const MapLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(
          color: AppColors.textPrimary,
          letterSpacing: 0,
        );
    return Material(
      color: AppColors.surface.withOpacity(0.94),
      elevation: 1,
      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Wrap(
          spacing: 12,
          runSpacing: 6,
          children: [
            for (final s in const [
              VesselStatus.normal,
              VesselStatus.emergency,
              VesselStatus.stale,
              VesselStatus.offline,
            ])
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration:
                        BoxDecoration(color: s.color, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 4),
                  Text(s.label, style: style),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
