import '../map/map_config.dart';

/// Where vessel, emergency and system data comes from.
enum DataSourceMode {
  /// In-process simulator. Every screen shows a "SIMULATED DATA" badge.
  mock,

  /// BlueHorizon backend (REST + realtime event service).
  remote,

  /// No server: subscribe directly to the MQTT topic the Ground Station
  /// publishes to and run the backend logic in the app.
  broker,
}

/// Runtime configuration read from `--dart-define` values.
///
/// Secrets (API keys, broker endpoints) are never committed to source; pass
/// them at build time, e.g.
/// `flutter run --dart-define=BH_DATA_SOURCE=remote --dart-define=BH_API_BASE_URL=...`.
class AppConfig {
  const AppConfig({
    required this.dataSourceMode,
    required this.apiBaseUrl,
    required this.realtimeUri,
    required this.mqttTopicRoot,
    this.brokerUri,
    this.brokerTopic = 'bluehorizon/gps',
    required this.map,
    required this.openMeteoMarineUrl,
    required this.openMeteoForecastUrl,
    required this.weatherCacheTtl,
  });

  factory AppConfig.fromEnvironment() {
    const mode = String.fromEnvironment('BH_DATA_SOURCE', defaultValue: 'mock');
    const realtime = String.fromEnvironment('BH_REALTIME_URL');
    const cacheMinutes =
        int.fromEnvironment('BH_WEATHER_CACHE_MINUTES', defaultValue: 30);
    return AppConfig(
      dataSourceMode: switch (mode) {
        'remote' => DataSourceMode.remote,
        'broker' => DataSourceMode.broker,
        _ => DataSourceMode.mock,
      },
      apiBaseUrl: const String.fromEnvironment(
        'BH_API_BASE_URL',
        defaultValue: 'http://localhost:8080/api/v1',
      ),
      realtimeUri: realtime.isEmpty ? null : Uri.tryParse(realtime),
      mqttTopicRoot: const String.fromEnvironment(
        'BH_MQTT_TOPIC_ROOT',
        defaultValue: 'bluehorizon',
      ),
      // Browsers can only speak MQTT over WebSockets; wss is required on
      // https pages. Native builds may also use mqtt:// or mqtts://.
      brokerUri: Uri.parse(const String.fromEnvironment(
        'BH_MQTT_URL',
        defaultValue: 'wss://broker.hivemq.com:8884/mqtt',
      )),
      brokerTopic: const String.fromEnvironment(
        'BH_MQTT_TOPIC',
        defaultValue: 'bluehorizon/gps',
      ),
      map: MapConfig.fromEnvironment(),
      openMeteoMarineUrl: const String.fromEnvironment(
        'OPEN_METEO_MARINE_URL',
        defaultValue: 'https://marine-api.open-meteo.com/v1/marine',
      ),
      openMeteoForecastUrl: const String.fromEnvironment(
        'OPEN_METEO_FORECAST_URL',
        defaultValue: 'https://api.open-meteo.com/v1/forecast',
      ),
      weatherCacheTtl: const Duration(minutes: cacheMinutes),
    );
  }

  final DataSourceMode dataSourceMode;
  final String apiBaseUrl;

  /// Realtime event endpoint of the backend, e.g. `wss://api.example.id/mqtt`.
  final Uri? realtimeUri;
  final String mqttTopicRoot;

  /// Broker the Ground Station publishes to (broker mode).
  final Uri? brokerUri;

  /// Topic carrying transmitter packets (broker mode).
  final String brokerTopic;

  /// MapLibre style, bathymetry and nautical tile sources.
  final MapConfig map;
  final String openMeteoMarineUrl;
  final String openMeteoForecastUrl;
  final Duration weatherCacheTtl;

  bool get isMock => dataSourceMode == DataSourceMode.mock;

  bool get isBroker => dataSourceMode == DataSourceMode.broker;

  /// Accounts, vessel records and emergencies are handled in the app
  /// rather than by a BlueHorizon server.
  bool get hasServer => dataSourceMode == DataSourceMode.remote;
}
