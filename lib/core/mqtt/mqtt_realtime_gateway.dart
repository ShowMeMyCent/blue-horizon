import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:mqtt_client/mqtt_client.dart';

import '../../shared/models/emergency_event.dart';
import '../../shared/models/ground_station.dart';
import '../../shared/models/telemetry.dart';
import '../realtime/realtime_gateway.dart';
import 'mqtt_client_factory.dart';

typedef MqttCredentials = ({String username, String password});

/// Subscribes to the backend's processed-event topics.
///
/// The app authenticates with the operator's session token instead of
/// embedding broker credentials. QoS 1 is used for emergency and Ground
/// Station topics; periodic telemetry uses QoS 0. Delivery is not trusted
/// blindly: repositories deduplicate by message id and resync over REST after
/// every reconnect.
class MqttRealtimeGateway implements RealtimeGateway {
  MqttRealtimeGateway({
    required this.uri,
    required this.topicRoot,
    required this.credentials,
  });

  final Uri? uri;
  final String topicRoot;
  final MqttCredentials? Function() credentials;

  final _events = StreamController<RealtimeEvent>.broadcast();
  final _links = StreamController<RealtimeLinkState>.broadcast();
  RealtimeLinkState _linkState = RealtimeLinkState.disconnected;
  MqttClient? _client;
  StreamSubscription<List<MqttReceivedMessage<MqttMessage>>>? _updates;

  String get _telemetryTopic => '$topicRoot/vessels/+/telemetry';
  String get _emergencyTopic => '$topicRoot/vessels/+/emergency';
  String get _groundStationTopic => '$topicRoot/system/groundstation/status';

  @override
  Stream<RealtimeEvent> get events => _events.stream;

  @override
  Stream<RealtimeLinkState> get linkStates => _links.stream;

  @override
  RealtimeLinkState get linkState => _linkState;

  @override
  Future<void> connect() async {
    if (_linkState == RealtimeLinkState.connected ||
        _linkState == RealtimeLinkState.connecting) {
      return;
    }
    final target = uri;
    if (target == null) {
      _setLink(RealtimeLinkState.failed);
      return;
    }
    _setLink(RealtimeLinkState.connecting);

    final clientId =
        'bh-app-${math.Random().nextInt(0x7fffffff).toRadixString(16)}';
    final client = createMqttClient(target, clientId)
      ..keepAlivePeriod = 30
      ..autoReconnect = true
      ..resubscribeOnAutoReconnect = true
      ..logging(on: false)
      ..onConnected = (() => _setLink(RealtimeLinkState.connected))
      ..onAutoReconnect = (() => _setLink(RealtimeLinkState.reconnecting))
      ..onAutoReconnected = (() => _setLink(RealtimeLinkState.connected))
      ..onDisconnected = (() => _setLink(RealtimeLinkState.disconnected));
    client.connectionMessage =
        MqttConnectMessage().withClientIdentifier(clientId).startClean();
    _client = client;

    try {
      final creds = credentials();
      await client.connect(creds?.username, creds?.password);
    } on Exception catch (e) {
      debugPrint('MQTT connect failed: $e');
      client.disconnect();
      _setLink(RealtimeLinkState.failed);
      return;
    }
    if (client.connectionStatus?.state != MqttConnectionState.connected) {
      _setLink(RealtimeLinkState.failed);
      return;
    }

    client
      ..subscribe(_telemetryTopic, MqttQos.atMostOnce)
      ..subscribe(_emergencyTopic, MqttQos.atLeastOnce)
      ..subscribe(_groundStationTopic, MqttQos.atLeastOnce);
    _updates = client.updates?.listen(_onMessages);
    _setLink(RealtimeLinkState.connected);
  }

  @override
  Future<void> disconnect() async {
    await _updates?.cancel();
    _updates = null;
    _client?.disconnect();
    _client = null;
    _setLink(RealtimeLinkState.disconnected);
  }

  void _setLink(RealtimeLinkState state) {
    if (_linkState == state) return;
    _linkState = state;
    _links.add(state);
  }

  void _onMessages(List<MqttReceivedMessage<MqttMessage>> messages) {
    for (final m in messages) {
      final payload = m.payload;
      if (payload is! MqttPublishMessage) continue;
      try {
        final json = jsonDecode(utf8.decode(payload.payload.message))
            as Map<String, dynamic>;
        final topic = m.topic;
        if (topic.endsWith('/telemetry')) {
          _events.add(TelemetryReceived(Telemetry.fromJson(json)));
        } else if (topic.endsWith('/emergency')) {
          _events.add(EmergencyChanged(EmergencyEvent.fromJson(json)));
        } else if (topic == _groundStationTopic) {
          _events.add(GroundStationChanged(GroundStationStatus.fromJson(json)));
        }
      } on Object catch (e) {
        // A malformed message must never break the stream.
        debugPrint('Ignoring malformed MQTT message on ${m.topic}: $e');
      }
    }
  }
}
