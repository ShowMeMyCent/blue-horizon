import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../shared/models/emergency_event.dart';
import '../../shared/models/telemetry.dart';
import '../../shared/models/vessel.dart';
import '../local_backend/local_maritime_backend.dart';
import '../realtime/realtime_gateway.dart';
import 'device_payload_parser.dart';
import 'mqtt_client_factory.dart';

/// Live mode without a BlueHorizon server: subscribes directly to the topic
/// the Ground Station receiver publishes to and runs the backend logic in
/// the app.
///
/// Limits (state them to operators): data is only received while the app is
/// open; records are kept in this browser/device only, so operators on
/// different devices do not share emergency status; a public broker has no
/// authentication, so anyone can read or publish on the topic.
class BrokerMaritimeBackend extends LocalMaritimeBackend {
  BrokerMaritimeBackend({
    required this.uri,
    required this.topic,
    required SharedPreferences prefs,
    super.clock,
  }) : _prefs = prefs {
    _restore();
  }

  final Uri uri;
  final String topic;
  final SharedPreferences _prefs;

  static const _storeKey = 'bh.broker.store.v1';

  /// Packets kept per vessel in memory / in browser storage.
  static const _memoryLimit = 5000;
  static const _persistLimit = 400;

  MqttClient? _client;
  StreamSubscription<List<MqttReceivedMessage<MqttMessage>>>? _updates;
  Timer? _saveTimer;

  int receivedMessages = 0;
  int ignoredMessages = 0;
  String? lastIgnoredReason;

  // ---------------------------------------------------------------- gateway

  @override
  Future<void> connect() async {
    if (linkState == RealtimeLinkState.connected ||
        linkState == RealtimeLinkState.connecting) {
      return;
    }
    setLink(RealtimeLinkState.connecting);
    final clientId =
        'bluehorizon-app-${math.Random().nextInt(0x7fffffff).toRadixString(16)}';
    final client = createMqttClient(uri, clientId)
      ..keepAlivePeriod = 30
      ..autoReconnect = true
      ..resubscribeOnAutoReconnect = true
      ..logging(on: false)
      ..onAutoReconnect = (() => setLink(RealtimeLinkState.reconnecting))
      ..onAutoReconnected = (() => setLink(RealtimeLinkState.connected))
      ..onDisconnected = (() => setLink(RealtimeLinkState.disconnected));
    client.connectionMessage =
        MqttConnectMessage().withClientIdentifier(clientId).startClean();
    _client = client;
    try {
      await client.connect();
    } on Object catch (e) {
      debugPrint('MQTT connect to $uri failed: $e');
      client.disconnect();
      setLink(RealtimeLinkState.failed);
      return;
    }
    if (client.connectionStatus?.state != MqttConnectionState.connected) {
      setLink(RealtimeLinkState.failed);
      return;
    }
    client.subscribe(topic, MqttQos.atLeastOnce);
    _updates = client.updates?.listen(_onMessages);
    setLink(RealtimeLinkState.connected);
  }

  @override
  Future<void> disconnect() async {
    await _updates?.cancel();
    _updates = null;
    _client?.disconnect();
    _client = null;
    setLink(RealtimeLinkState.disconnected);
  }

  @override
  Future<void> dispose() async {
    _saveTimer?.cancel();
    _save();
    await disconnect();
    await super.dispose();
  }

  void _onMessages(List<MqttReceivedMessage<MqttMessage>> messages) {
    for (final m in messages) {
      final payload = m.payload;
      if (payload is! MqttPublishMessage) continue;
      handlePayload(
        utf8.decode(payload.payload.message, allowMalformed: true),
        topic: m.topic,
      );
    }
  }

  /// Parses one MQTT payload and feeds it into the pipeline. Malformed or
  /// fix-less packets are counted and skipped; they never break the stream.
  @visibleForTesting
  void handlePayload(String text, {String? topic}) {
    receivedMessages++;
    try {
      ingest(DevicePayloadParser.parse(text, receivedAt: clock()));
    } on DevicePayloadException catch (e) {
      ignoredMessages++;
      lastIgnoredReason = e.message;
      debugPrint('Ignored packet on ${topic ?? this.topic}: ${e.message}');
    }
  }

  /// Writes the store immediately (normally debounced by one second).
  @visibleForTesting
  void flush() {
    _saveTimer?.cancel();
    _save();
  }

  // ------------------------------------------------------------- pipeline

  @override
  void ingest(Telemetry packet, {bool publish = true}) {
    super.ingest(packet, publish: publish);
    final list = history[packet.deviceId]!;
    if (list.length > _memoryLimit) {
      list.removeRange(0, list.length - _memoryLimit);
    }
  }

  /// Unique across reloads and devices: vessel + reception time.
  @override
  String newEmergencyId(Telemetry packet) {
    final t = packet.receivedAt.toUtc();
    String two(int v) => v.toString().padLeft(2, '0');
    return 'EMG-${packet.deviceId}-${t.year}${two(t.month)}${two(t.day)}-'
        '${two(t.hour)}${two(t.minute)}${two(t.second)}';
  }

  @override
  void onStoreChanged() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(seconds: 1), _save);
  }

  // ---------------------------------------------------------- persistence

  void _save() {
    final data = {
      'vessels': [
        for (final v in vessels.values)
          {
            'device_id': v.deviceId,
            'name': v.name,
            'registration_number': v.registrationNumber,
            'home_port': v.homePort,
            'owner_name': v.ownerName,
          },
      ],
      'history': {
        for (final e in history.entries)
          e.key: [
            for (final t in e.value.length > _persistLimit
                ? e.value.sublist(e.value.length - _persistLimit)
                : e.value)
              t.toJson(),
          ],
      },
      'emergencies': [for (final e in emergencies.values) e.toJson()],
    };
    unawaited(_prefs.setString(_storeKey, jsonEncode(data)));
  }

  void _restore() {
    final raw = _prefs.getString(_storeKey);
    if (raw == null) return;
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      for (final v in data['vessels'] as List<dynamic>) {
        final vessel = Vessel.fromJson(v as Map<String, dynamic>);
        vessels[vessel.deviceId] = vessel;
      }
      (data['history'] as Map<String, dynamic>).forEach((id, list) {
        history[id] = [
          for (final t in list as List<dynamic>)
            Telemetry.fromJson(t as Map<String, dynamic>),
        ];
      });
      for (final e in data['emergencies'] as List<dynamic>) {
        final event = EmergencyEvent.fromJson(e as Map<String, dynamic>);
        emergencies[event.id] = event;
      }
    } on Object catch (e) {
      // A corrupt store must not stop the app from receiving new data.
      debugPrint('Discarding unreadable local store: $e');
      unawaited(_prefs.remove(_storeKey));
    }
  }
}
