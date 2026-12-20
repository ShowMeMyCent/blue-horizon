import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

/// Native client. Supports `mqtts://` (TLS over TCP), `mqtt://`, `wss://`
/// and `ws://`.
MqttClient createMqttClient(Uri uri, String clientId) {
  final isWebSocket = uri.scheme == 'ws' || uri.scheme == 'wss';
  final secure = uri.scheme == 'mqtts' || uri.scheme == 'wss';
  final port = uri.hasPort
      ? uri.port
      : (secure ? (isWebSocket ? 443 : 8883) : (isWebSocket ? 80 : 1883));
  final server =
      isWebSocket ? '${uri.scheme}://${uri.host}${uri.path}' : uri.host;
  final client = MqttServerClient.withPort(server, clientId, port);
  if (isWebSocket) {
    client.useWebSocket = true;
  } else {
    client.secure = secure;
  }
  return client;
}
