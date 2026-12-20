import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../features/analytics/presentation/pages/analytics_page.dart';
import '../../features/authentication/presentation/bloc/auth_bloc.dart';
import '../../features/authentication/presentation/pages/login_page.dart';
import '../../features/dashboard/presentation/pages/overview_page.dart';
import '../../features/emergency/presentation/pages/emergency_center_page.dart';
import '../../features/emergency/presentation/pages/emergency_detail_page.dart';
import '../../features/marine_weather/presentation/pages/marine_weather_page.dart';
import '../../features/settings/presentation/pages/settings_page.dart';
import '../../features/vessel_monitoring/presentation/pages/vessel_history_page.dart';
import '../../features/vessel_monitoring/presentation/pages/vessel_monitoring_page.dart';
import '../layout/app_shell.dart';
import '../layout/authenticated_scope.dart';
import 'routes.dart';

/// Bridges a bloc stream to [Listenable] so the router re-evaluates
/// redirects on auth changes.
class _StreamListenable extends ChangeNotifier {
  _StreamListenable(Stream<Object?> stream) {
    _subscription = stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<Object?> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}

Page<void> _tab(Widget child) => NoTransitionPage<void>(child: child);

GoRouter createRouter(AuthBloc auth) {
  return GoRouter(
    initialLocation: Routes.overview,
    refreshListenable: _StreamListenable(auth.stream),
    redirect: (context, state) {
      final atLogin = state.matchedLocation == Routes.login;
      if (!auth.state.isAuthenticated) return atLogin ? null : Routes.login;
      return atLogin ? Routes.overview : null;
    },
    routes: [
      GoRoute(
        path: Routes.login,
        builder: (context, state) => const LoginPage(),
      ),
      ShellRoute(
        builder: (context, state, child) => AuthenticatedScope(
          child: AppShell(location: state.matchedLocation, child: child),
        ),
        routes: [
          GoRoute(
            path: Routes.overview,
            pageBuilder: (_, __) => _tab(const OverviewPage()),
          ),
          GoRoute(
            path: Routes.vessels,
            pageBuilder: (_, __) => _tab(const VesselMonitoringPage()),
            routes: [
              GoRoute(
                path: ':id/history',
                builder: (_, state) => VesselHistoryPage(
                  deviceId: state.pathParameters['id']!,
                ),
              ),
            ],
          ),
          GoRoute(
            path: Routes.weather,
            pageBuilder: (_, __) => _tab(const MarineWeatherPage()),
          ),
          GoRoute(
            path: Routes.emergency,
            pageBuilder: (_, __) => _tab(const EmergencyCenterPage()),
            routes: [
              GoRoute(
                path: ':id',
                builder: (_, state) => EmergencyDetailPage(
                  emergencyId: state.pathParameters['id']!,
                ),
              ),
            ],
          ),
          GoRoute(
            path: Routes.analytics,
            pageBuilder: (_, __) => _tab(const AnalyticsPage()),
          ),
          GoRoute(
            path: Routes.settings,
            pageBuilder: (_, __) => _tab(const SettingsPage()),
          ),
        ],
      ),
    ],
  );
}
