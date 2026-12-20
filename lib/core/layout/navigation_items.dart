import 'package:flutter/material.dart';

import '../routing/routes.dart';

class NavItem {
  const NavItem(this.label, this.icon, this.selectedIcon, this.route);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String route;
}

abstract final class NavigationItems {
  static const desktop = [
    NavItem('Overview', Icons.space_dashboard_outlined,
        Icons.space_dashboard_rounded, Routes.overview),
    NavItem('Vessel Monitoring', Icons.map_outlined, Icons.map_rounded,
        Routes.vessels),
    NavItem('Marine Weather', Icons.waves_outlined, Icons.waves_rounded,
        Routes.weather),
    NavItem('Emergency Center', Icons.sos_outlined, Icons.sos_rounded,
        Routes.emergency),
    NavItem('Analytics', Icons.insights_outlined, Icons.insights_rounded,
        Routes.analytics),
    NavItem('Settings', Icons.settings_outlined, Icons.settings_rounded,
        Routes.settings),
  ];

  static const mobile = [
    NavItem('Home', Icons.home_outlined, Icons.home_rounded, Routes.overview),
    NavItem('Map', Icons.map_outlined, Icons.map_rounded, Routes.vessels),
    NavItem('Alerts', Icons.notifications_none_rounded,
        Icons.notifications_rounded, Routes.emergency),
    NavItem('Profile', Icons.person_outline_rounded, Icons.person_rounded,
        Routes.settings),
  ];

  /// Index of the item whose route prefixes [location], or -1.
  static int indexOf(List<NavItem> items, String location) =>
      items.indexWhere((i) => location.startsWith(i.route));
}
