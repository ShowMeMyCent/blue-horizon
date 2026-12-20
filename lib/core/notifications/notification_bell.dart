import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../routing/routes.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import 'notification_cubit.dart';
import 'notification_service.dart';

/// Notification centre in the top bar.
class NotificationBell extends StatelessWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<NotificationCubit, NotificationState>(
      builder: (context, state) {
        return MenuAnchor(
          alignmentOffset: const Offset(-260, 4),
          onOpen: () => context.read<NotificationCubit>().markAllRead(),
          builder: (context, controller, _) => IconButton(
            tooltip: 'Notifications',
            onPressed: () =>
                controller.isOpen ? controller.close() : controller.open(),
            icon: Badge(
              isLabelVisible: state.unread > 0,
              backgroundColor: AppColors.emergency,
              label: Text('${state.unread}'),
              child: const Icon(Icons.notifications_none_rounded),
            ),
          ),
          menuChildren: [
            SizedBox(
              width: 320,
              child: state.items.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('No notifications this session.'),
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final n in state.items.take(8))
                          MenuItemButton(
                            onPressed: n.emergencyId == null
                                ? null
                                : () => context.push(
                                    Routes.emergencyDetail(n.emergencyId!)),
                            leadingIcon: Icon(
                              n.severity == NotificationSeverity.emergency
                                  ? Icons.sos_rounded
                                  : Icons.info_outline,
                              color:
                                  n.severity == NotificationSeverity.emergency
                                      ? AppColors.emergency
                                      : AppColors.primary,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(n.title,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600)),
                                  Text(
                                    '${n.body} · ${Formatters.time(n.timestamp)}',
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }
}
