import 'package:mqtt_client/mqtt_browser_client.dart';
import 'package:mqtt_client/mqtt_client.dart';

/// Browsers can only use MQTT over WebSockets (`wss://` recommended).
MqttClient createMqttClient(Uri uri, String clientId) {
  final secure = uri.scheme == 'wss';
  final client = MqttBrowserClient(
    '${secure ? 'wss' : 'ws'}://${uri.host}${uri.path}',
    clientId,
  );
  client.port = uri.hasPort ? uri.port : (secure ? 443 : 80);
  return client;
}
