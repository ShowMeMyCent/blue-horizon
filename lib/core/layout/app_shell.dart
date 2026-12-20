import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../features/emergency/presentation/bloc/emergency_bloc.dart';
import '../../features/emergency/presentation/widgets/emergency_banner.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../widgets/app_logo.dart';
import 'breakpoints.dart';
import 'navigation_items.dart';
import 'top_bar.dart';

/// Responsive frame: sidebar on desktop, navigation rail on tablet and
/// bottom navigation on phones. The emergency banner sits above every page.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final size = context.screenSize;
    final content = Column(
      children: [
        const EmergencyBanner(),
        Expanded(child: child),
      ],
    );

    if (size == ScreenSize.mobile) {
      return Scaffold(
        appBar: const MobileTopBar(),
        body: SafeArea(top: false, child: content),
        bottomNavigationBar: _MobileNavigation(location: location),
      );
    }
    return Scaffold(
      body: Row(
        children: [
          _Sidebar(location: location, extended: size == ScreenSize.desktop),
          const VerticalDivider(width: 1),
          Expanded(
            child: Column(
              children: [
                const DesktopTopBar(),
                Expanded(child: content),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OpenAlertsBadge extends StatelessWidget {
  const _OpenAlertsBadge({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final count =
        context.select<EmergencyBloc, int>((b) => b.state.open.length);
    return Badge(
      isLabelVisible: count > 0,
      backgroundColor: AppColors.emergency,
      label: Text('$count'),
      child: child,
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.location, required this.extended});

  final String location;
  final bool extended;

  @override
  Widget build(BuildContext context) {
    const items = NavigationItems.desktop;
    final selected = NavigationItems.indexOf(items, location);
    Widget icon(NavItem item, IconData data) => item.route == items[3].route
        ? _OpenAlertsBadge(child: Icon(data))
        : Icon(data);

    return NavigationRail(
      extended: extended,
      minExtendedWidth: 232,
      backgroundColor: AppColors.surface,
      indicatorColor: AppColors.primarySoft,
      selectedIndex: selected < 0 ? null : selected,
      onDestinationSelected: (i) => context.go(items[i].route),
      labelType:
          extended ? NavigationRailLabelType.none : NavigationRailLabelType.all,
      leading: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: extended
            ? const SizedBox(height: 8)
            : const AppLogo(variant: AppLogoVariant.mark, height: 30),
      ),
      selectedLabelTextStyle: const TextStyle(
        color: AppColors.primary,
        fontWeight: FontWeight.w600,
      ),
      unselectedLabelTextStyle: const TextStyle(color: AppColors.textPrimary),
      destinations: [
        for (final item in items)
          NavigationRailDestination(
            icon: icon(item, item.icon),
            selectedIcon: icon(item, item.selectedIcon),
            label: Text(item.label),
          ),
      ],
    );
  }
}

class _MobileNavigation extends StatelessWidget {
  const _MobileNavigation({required this.location});

  final String location;

  @override
  Widget build(BuildContext context) {
    const items = NavigationItems.mobile;
    final selected = NavigationItems.indexOf(items, location);
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: NavigationBar(
        height: 64,
        selectedIndex: selected < 0 ? 0 : selected,
        onDestinationSelected: (i) => context.go(items[i].route),
        destinations: [
          for (final item in items)
            NavigationDestination(
              icon: item.route == items[2].route
                  ? _OpenAlertsBadge(child: Icon(item.icon))
                  : Icon(item.icon),
              selectedIcon: item.route == items[2].route
                  ? _OpenAlertsBadge(child: Icon(item.selectedIcon))
                  : Icon(item.selectedIcon),
              label: item.label,
            ),
        ],
      ),
    );
  }
}
