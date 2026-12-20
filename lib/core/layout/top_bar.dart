import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../features/authentication/presentation/bloc/auth_bloc.dart';
import '../connection/connection_status_chip.dart';
import '../notifications/notification_bell.dart';
import '../routing/routes.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../utils/formatters.dart';
import '../widgets/app_logo.dart';
import '../widgets/now_builder.dart';
import '../widgets/simulated_data_badge.dart';

class DesktopTopBar extends StatelessWidget {
  const DesktopTopBar({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          InkWell(
            onTap: () => context.go(Routes.overview),
            child: const AppLogo(height: 36),
          ),
          const SizedBox(width: AppSpacing.lg),
          const SimulatedDataBadge(),
          const Spacer(),
          const ConnectionStatusChip(),
          const SizedBox(width: AppSpacing.lg),
          NowBuilder(
            period: const Duration(seconds: 1),
            builder: (context, now) => Text(
              Formatters.clock(now),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          const NotificationBell(),
          const SizedBox(width: AppSpacing.xs),
          const _UserMenu(),
        ],
      ),
    );
  }
}

class MobileTopBar extends StatelessWidget implements PreferredSizeWidget {
  const MobileTopBar({super.key});

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      titleSpacing: AppSpacing.lg,
      title: const Row(
        children: [
          AppLogo(height: 30),
          SizedBox(width: AppSpacing.sm),
          Flexible(child: SimulatedDataBadge()),
        ],
      ),
      shape: const Border(bottom: BorderSide(color: AppColors.border)),
      actions: const [
        ConnectionStatusChip(compact: true),
        NotificationBell(),
        SizedBox(width: AppSpacing.xs),
      ],
    );
  }
}

class _UserMenu extends StatelessWidget {
  const _UserMenu();

  @override
  Widget build(BuildContext context) {
    final user = context.select<AuthBloc, String?>((b) => b.state.user?.name);
    final role =
        context.select<AuthBloc, String?>((b) => b.state.user?.role.label);
    final initials = (user ?? '?')
        .split(' ')
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0])
        .join();
    return PopupMenuButton<String>(
      tooltip: 'Account',
      offset: const Offset(0, 48),
      onSelected: (v) {
        if (v == 'settings') context.go(Routes.settings);
        if (v == 'logout') {
          context.read<AuthBloc>().add(const AuthLogoutRequested());
        }
      },
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'settings', child: Text('Profile & settings')),
        PopupMenuItem(value: 'logout', child: Text('Sign out')),
      ],
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: AppColors.primarySoft,
            child: Text(
              initials,
              style: const TextStyle(
                color: AppColors.primary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(user ?? '', style: Theme.of(context).textTheme.labelLarge),
              Text(role ?? '', style: Theme.of(context).textTheme.labelSmall),
            ],
          ),
          const Icon(Icons.expand_more, size: 18),
        ],
      ),
    );
  }
}
