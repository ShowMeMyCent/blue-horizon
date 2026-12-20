import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/notifications/notification_cubit.dart';
import '../../../../core/notifications/notification_service.dart';
import '../../../../core/routing/routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../settings/presentation/bloc/settings_cubit.dart';
import '../bloc/emergency_bloc.dart';

/// Pops a dialog for new SOS events (if enabled) and shows workflow
/// feedback as snack bars.
class EmergencyAlertListener extends StatelessWidget {
  const EmergencyAlertListener({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<NotificationCubit, NotificationState>(
          listenWhen: (a, b) => a.latest != b.latest && b.latest != null,
          listener: (context, state) {
            final n = state.latest!;
            if (n.severity != NotificationSeverity.emergency) return;
            if (!context.read<SettingsCubit>().state.settings.emergencyPopups) {
              return;
            }
            final event = n.emergencyId == null
                ? null
                : context.read<EmergencyBloc>().state.events[n.emergencyId];
            showDialog<void>(
              context: context,
              barrierDismissible: false,
              builder: (dialogContext) => AlertDialog(
                icon: const Icon(Icons.sos_rounded,
                    color: AppColors.emergency, size: 40),
                title: Text(n.title),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(n.body, textAlign: TextAlign.center),
                    if (event != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        '${Formatters.coordinates(event.sosPosition.latitude, event.sosPosition.longitude)}\n'
                        'Received ${Formatters.dateTime(event.receivedAt, seconds: true)}',
                        textAlign: TextAlign.center,
                        style: Theme.of(dialogContext).textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    child: const Text('Dismiss'),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                        backgroundColor: AppColors.emergency),
                    onPressed: () {
                      Navigator.of(dialogContext).pop();
                      if (n.emergencyId != null) {
                        context.go(Routes.emergencyDetail(n.emergencyId!));
                      }
                    },
                    child: const Text('Open emergency'),
                  ),
                ],
              ),
            );
          },
        ),
        BlocListener<EmergencyBloc, EmergencyState>(
          listenWhen: (a, b) => a.feedback != b.feedback && b.feedback != null,
          listener: (context, state) {
            final f = state.feedback!;
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(
                behavior: SnackBarBehavior.floating,
                backgroundColor:
                    f.isError ? AppColors.emergency : AppColors.navy,
                content: Text(f.message),
              ));
            context
                .read<EmergencyBloc>()
                .add(const EmergencyFeedbackDismissed());
          },
        ),
      ],
      child: child,
    );
  }
}
