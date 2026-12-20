import 'package:blue_horizon/core/mqtt/broker_maritime_backend.dart';
import 'package:blue_horizon/core/realtime/realtime_gateway.dart';
import 'package:blue_horizon/shared/models/emergency_event.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fixtures.dart';

void main() {
  late SharedPreferences prefs;
  var now = DateTime.utc(2026, 12, 20, 3);

  BrokerMaritimeBackend backend() => BrokerMaritimeBackend(
        uri: Uri.parse('wss://broker.example/mqtt'),
        topic: 'bluehorizon/gps',
        prefs: prefs,
        clock: () => now,
      );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    now = DateTime.utc(2026, 12, 20, 3);
  });

  test('transmitter CSV becomes a tracked vessel with its fix', () async {
    final b = backend();
    final events = <RealtimeEvent>[];
    b.events.listen(events.add);
    b.handlePayload('GPS,TX01,-8.512345,111.789012,9,12.40');
    await Future<void>.delayed(Duration.zero);

    final fleet = await b.fetchFleet();
    expect(fleet.single.vessel.deviceId, 'TX01');
    expect(fleet.single.vessel.registrationNumber, 'Unregistered');
    expect(fleet.single.latest!.satellites, 9);
    expect(events.whereType<TelemetryReceived>(), hasLength(1));
    expect(b.receivedMessages, 1);
  });

  test('bad packets are counted, skipped and do not stop the stream', () async {
    final b = backend();
    b
      ..handlePayload('GPS,TX01,0,0,0,0')
      ..handlePayload('garbage')
      ..handlePayload('GPS,TX01,-8.5,111.7,6,1.0');
    expect(b.ignoredMessages, 2);
    expect(b.lastIgnoredReason, contains('Expected TYPE,ID,LAT,LNG'));
    expect(
        await b.fetchHistory(
            'TX01', now.subtract(const Duration(days: 1)), now),
        hasLength(1));
  });

  test('SOS opens an emergency that GPS does not clear', () async {
    final b = backend()..handlePayload('SOS,TX01,-8.5,111.7');
    now = now.add(const Duration(seconds: 10));
    b.handlePayload('GPS,TX01,-8.6,111.8,8,2.0');

    final open = (await b.fetchEmergencies()).single;
    expect(open.status, EmergencyStatus.active);
    expect(open.id, 'EMG-TX01-20261220-030000');
    expect(open.lastKnownPosition.latitude, -8.6);
  });

  test('vessels, track and emergency workflow survive a reload', () async {
    final first = backend()
      ..handlePayload('GPS,TX01,-8.5,111.7,9,1.0')
      ..handlePayload('SOS,TX01,-8.51,111.71');
    final id = (await first.fetchEmergencies()).single.id;
    await first.applyEmergencyAction(id, EmergencyActionType.acknowledged,
        operator: operatorUser);
    first.flush();

    final reloaded = backend();
    final restored = (await reloaded.fetchEmergencies()).single;
    expect(restored.status, EmergencyStatus.acknowledged);
    expect(restored.actions.last.operatorName, operatorUser.name);
    expect(
        await reloaded.fetchHistory(
            'TX01', now.subtract(const Duration(hours: 1)), now),
        hasLength(2));
  });

  test('a corrupt store is discarded instead of crashing', () async {
    await prefs.setString('bh.broker.store.v1', '{broken');
    final b = backend();
    expect(await b.fetchFleet(), isEmpty);
    expect(prefs.getString('bh.broker.store.v1'), isNull);
  });
}
