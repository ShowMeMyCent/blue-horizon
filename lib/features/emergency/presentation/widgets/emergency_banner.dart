import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/now_builder.dart';
import '../../../../shared/models/emergency_event.dart';
import '../bloc/emergency_bloc.dart';

/// Persistent strip above every page while any SOS is open. Solid red while
/// unacknowledged; outlined once an operator has acknowledged it.
class EmergencyBanner extends StatelessWidget {
  const EmergencyBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocSelector<EmergencyBloc, EmergencyState, List<EmergencyEvent>>(
      selector: (s) => s.open,
      builder: (context, open) {
        if (open.isEmpty) return const SizedBox.shrink();
        final first = open.first;
        final unacknowledged =
            open.where((e) => e.status == EmergencyStatus.active).length;
        final solid = unacknowledged > 0;
        final fg = solid ? Colors.white : AppColors.emergency;
        return Semantics(
          liveRegion: true,
          label: '${open.length} open emergency alerts',
          child: Material(
            color: solid ? AppColors.emergency : AppColors.emergencySoft,
            child: InkWell(
              onTap: () => context.go(open.length == 1
                  ? Routes.emergencyDetail(first.id)
                  : Routes.emergency),
              child: Container(
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: solid
                          ? AppColors.emergency
                          : AppColors.emergency.withOpacity(0.4),
                    ),
                  ),
                ),
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg, vertical: AppSpacing.sm + 2),
                child: NowBuilder(
                  builder: (context, now) => Row(
                    children: [
                      Icon(Icons.sos_rounded, color: fg),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Text(
                          open.length == 1
                              ? '${first.status.label.toUpperCase()} · '
                                  '${first.vesselName} (${first.deviceId}) · '
                                  '${Formatters.relative(first.receivedAt, now: now)}'
                              : '${open.length} OPEN EMERGENCIES · '
                                  '$unacknowledged unacknowledged · latest: '
                                  '${first.vesselName}',
                          style: TextStyle(
                            color: fg,
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        'VIEW',
                        style:
                            TextStyle(color: fg, fontWeight: FontWeight.w700),
                      ),
                      Icon(Icons.chevron_right, color: fg),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
