import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/authentication/data/auth_repository_impl.dart';
import '../../features/authentication/domain/auth_repository.dart';
import '../../features/emergency/data/emergency_data_source.dart';
import '../../features/emergency/data/emergency_repository_impl.dart';
import '../../features/emergency/domain/emergency_repository.dart';
import '../../features/marine_weather/data/marine_weather_repository_impl.dart';
import '../../features/marine_weather/data/open_meteo_marine_data_source.dart';
import '../../features/marine_weather/domain/marine_conditions.dart';
import '../../features/settings/data/settings_repository_impl.dart';
import '../../features/settings/domain/app_settings.dart';
import '../../features/vessel_monitoring/data/vessel_data_source.dart';
import '../../features/vessel_monitoring/data/vessel_repository_impl.dart';
import '../../features/vessel_monitoring/domain/vessel_repository.dart';
import '../../shared/repositories/fleet_monitor.dart';
import '../../shared/repositories/ground_station_data_sources.dart';
import '../../shared/repositories/system_status_repository.dart';
import '../config/app_config.dart';
import '../map/map_config.dart';
import '../map/user_location_service.dart';
import '../mock/mock_maritime_backend.dart';
import '../local_backend/local_maritime_backend.dart';
import '../mqtt/broker_maritime_backend.dart';
import '../mqtt/mqtt_realtime_gateway.dart';
import '../network/api_client.dart';
import '../notifications/notification_service.dart';
import '../realtime/realtime_gateway.dart';

final sl = GetIt.instance;

/// Wires data sources to repositories according to [AppConfig]. Both the
/// web dashboard and the mobile app use the same graph.
///
/// [mockBackend] lets tests inject a simulator with controlled timing.
Future<void> configureDependencies(
  AppConfig config, {
  MockMaritimeBackend? mockBackend,
}) async {
  final prefs = await SharedPreferences.getInstance();
  sl
    ..registerSingleton<AppConfig>(config)
    ..registerSingleton<SharedPreferences>(prefs);

  final settings = SettingsRepositoryImpl(prefs);
  await settings.load();
  sl.registerSingleton<SettingsRepository>(settings);

  final api = createApiClient(
    config,
    token: () => sl<AuthRepository>().session?.accessToken,
  );

  late final RealtimeGateway gateway;
  late final VesselDataSource vesselSource;
  late final EmergencyDataSource emergencySource;
  late final GroundStationDataSource stationSource;
  late final AuthDataSource authSource;

  if (!config.hasServer) {
    // Simulator or live MQTT: the backend logic runs inside the app.
    final LocalMaritimeBackend backend;
    if (config.isBroker) {
      backend = BrokerMaritimeBackend(
        uri: config.brokerUri!,
        topic: config.brokerTopic,
        prefs: prefs,
      );
      sl.registerSingleton<BrokerMaritimeBackend>(
          backend as BrokerMaritimeBackend);
    } else {
      backend = mockBackend ?? MockMaritimeBackend();
      sl.registerSingleton<MockMaritimeBackend>(backend as MockMaritimeBackend);
    }
    sl.registerSingleton<LocalMaritimeBackend>(backend);
    gateway = backend;
    vesselSource = VesselLocalDataSource(backend);
    emergencySource = EmergencyLocalDataSource(backend);
    stationSource = GroundStationLocalDataSource(backend);
    authSource = const AuthMockDataSource();
  } else {
    gateway = MqttRealtimeGateway(
      uri: config.realtimeUri,
      topicRoot: config.mqttTopicRoot,
      credentials: () {
        final s = sl<AuthRepository>().session;
        return s == null
            ? null
            : (username: s.user.id, password: s.accessToken);
      },
    );
    vesselSource = VesselRemoteDataSource(api);
    emergencySource = EmergencyRemoteDataSource(api);
    stationSource = GroundStationRemoteDataSource(api);
    authSource = AuthRemoteDataSource(api);
  }

  final vessels =
      VesselRepositoryImpl(dataSource: vesselSource, gateway: gateway);
  final emergencies =
      EmergencyRepositoryImpl(dataSource: emergencySource, gateway: gateway);

  // Third-party weather requests use a separate client so the BlueHorizon
  // bearer token is never sent to the provider.
  final weatherDio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 15),
  ));

  sl
    ..registerSingleton<RealtimeGateway>(gateway)
    ..registerSingleton<AuthRepository>(AuthRepositoryImpl(authSource, prefs))
    ..registerSingleton<VesselRepository>(vessels)
    ..registerSingleton<EmergencyRepository>(emergencies)
    ..registerSingleton<SystemStatusRepository>(
      SystemStatusRepository(gateway: gateway, dataSource: stationSource),
    )
    ..registerSingleton<MarineWeatherRepository>(
      MarineWeatherRepositoryImpl(
        dataSource: OpenMeteoMarineDataSource(
          dio: weatherDio,
          marineUrl: config.openMeteoMarineUrl,
          forecastUrl: config.openMeteoForecastUrl,
        ),
        ttl: config.weatherCacheTtl,
      ),
    )
    ..registerSingleton<NotificationService>(InAppNotificationService())
    ..registerSingleton<FleetMonitor>(FleetMonitor(
      vessels: vessels,
      emergencies: emergencies,
      settings: settings,
      gateway: gateway,
    ))
    ..registerSingleton<MapConfig>(config.map)
    ..registerSingleton<UserLocationService>(const UserLocationService());
}
