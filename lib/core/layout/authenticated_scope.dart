import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../features/authentication/domain/auth_repository.dart';
import '../../features/dashboard/presentation/bloc/dashboard_bloc.dart';
import '../../features/emergency/presentation/bloc/emergency_bloc.dart';
import '../../features/emergency/presentation/widgets/emergency_alert_listener.dart';
import '../../features/marine_weather/domain/marine_conditions.dart';
import '../../features/marine_weather/presentation/bloc/marine_weather_bloc.dart';
import '../../features/settings/domain/app_settings.dart';
import '../../features/settings/presentation/bloc/settings_cubit.dart';
import '../../features/vessel_monitoring/presentation/bloc/map_layers_cubit.dart';
import '../../features/vessel_monitoring/presentation/bloc/vessel_bloc.dart';
import '../../shared/repositories/fleet_monitor.dart';
import '../../shared/repositories/system_status_repository.dart';
import '../connection/connection_bloc.dart';
import '../di/injector.dart';
import '../map/map_config.dart';
import '../notifications/notification_cubit.dart';
import '../notifications/notification_service.dart';
import '../realtime/realtime_gateway.dart';

/// Feature blocs that exist only while an operator is signed in. Shared by
/// the desktop and mobile layouts.
class AuthenticatedScope extends StatelessWidget {
  const AuthenticatedScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final settings = sl<SettingsRepository>().current;
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => ConnectionBloc(
            repository: sl<SystemStatusRepository>(),
            connectivity:
                sl.isRegistered<Connectivity>() ? sl<Connectivity>() : null,
          )..add(const ConnectionMonitoringStarted()),
        ),
        BlocProvider(
            create: (_) => NotificationCubit(sl<NotificationService>())),
        BlocProvider(create: (_) => SettingsCubit(sl<SettingsRepository>())),
        // Map overlay toggles persist across pages for the session.
        BlocProvider(
          create: (_) => MapLayersCubit(
            bathymetryOn: sl<MapConfig>().hasDepthBands,
          ),
        ),
        BlocProvider(
          create: (_) => VesselBloc(sl<FleetMonitor>())
            ..add(const VesselMonitoringStarted()),
        ),
        BlocProvider(
          create: (_) =>
              DashboardBloc(sl<FleetMonitor>())..add(const DashboardStarted()),
        ),
        BlocProvider(
          create: (_) => EmergencyBloc(
            repository: sl(),
            notifications: sl<NotificationService>(),
            currentUser: () => sl<AuthRepository>().session?.user,
            linkStates: sl<RealtimeGateway>().linkStates,
          )..add(const EmergencyMonitoringStarted()),
        ),
        BlocProvider(
          create: (_) => MarineWeatherBloc(
            repository: sl<MarineWeatherRepository>(),
            initialRadiusKm: settings.defaultRadiusKm,
            nearbySamples: settings.showNearbyWeatherSamples,
          ),
        ),
      ],
      child: _SelectionWeatherSync(
        child: EmergencyAlertListener(child: child),
      ),
    );
  }
}

/// Keeps the weather forecast pointed at the selected vessel's position.
class _SelectionWeatherSync extends StatelessWidget {
  const _SelectionWeatherSync({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return BlocListener<VesselBloc, VesselState>(
      listenWhen: (a, b) =>
          a.selectedId != b.selectedId ||
          a.selected?.position != b.selected?.position,
      listener: (context, state) {
        final weather = context.read<MarineWeatherBloc>();
        final selected = state.selected;
        final position = selected?.position;
        if (selected == null || position == null) {
          weather.add(const MarineWeatherCleared());
        } else {
          weather.add(MarineWeatherTargetChanged(
            targetId: selected.id,
            position: position,
          ));
        }
      },
      child: child,
    );
  }
}
