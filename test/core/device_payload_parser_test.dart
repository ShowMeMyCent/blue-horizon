import 'package:blue_horizon/core/mqtt/device_payload_parser.dart';
import 'package:blue_horizon/shared/models/telemetry.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime.utc(2026, 12, 20, 3, 15, 42);

Telemetry _parse(String s) => DevicePayloadParser.parse(s, receivedAt: _now);

void main() {
  group('CSV from the LoRa transmitter firmware', () {
    test('parses GPS,ID,LAT,LNG,SATS,ALT exactly as sendGPS() builds it', () {
      final t = _parse('GPS,TX01,-8.512345,111.789012,9,12.40');
      expect(t.deviceId, 'TX01');
      expect(t.latitude, -8.512345);
      expect(t.longitude, 111.789012);
      expect(t.satellites, 9);
      expect(t.altitudeM, 12.4);
      expect(t.messageType, TelemetryMessageType.gps);
      expect(t.isSos, isFalse);
      // No device clock in the packet: reception time is used.
      expect(t.timestamp, _now);
      expect(t.receivedAt, _now);
      expect(t.rssi, isNull);
    });

    test('accepts receiver-appended RSSI and SNR', () {
      final t = _parse('GPS,TX01,-8.5,111.7,7,3.0,-97,6.25');
      expect(t.rssi, -97);
      expect(t.snr, 6.25);
    });

    test('SOS packets raise an emergency', () {
      final t = _parse('SOS,TX01,-8.5,111.7');
      expect(t.isSos, isTrue);
      expect(t.messageType, TelemetryMessageType.sos);
    });

    test('tolerates whitespace and lowercase type', () {
      expect(_parse('  gps , TX02 , -8.4 , 111.6 \r\n').deviceId, 'TX02');
    });

    test('identical packets in the same second share an id (dedupe)', () {
      final a = _parse('GPS,TX01,-8.5,111.7,9,1');
      final b = _parse('GPS,TX01,-8.5,111.7,9,1');
      expect(a.messageId, b.messageId);
      final later = DevicePayloadParser.parse('GPS,TX01,-8.5,111.7,9,1',
          receivedAt: _now.add(const Duration(seconds: 10)));
      expect(later.messageId, isNot(a.messageId));
    });
  });

  group('JSON (BlueHorizon spec)', () {
    test('parses the spec example', () {
      final t = _parse('{"device_id":"SHIP_001","latitude":-8.09512,'
          '"longitude":111.90231,"timestamp":"2026-12-14T08:00:00Z",'
          '"status":"NORMAL","message_type":"GPS","battery_voltage":3.9,'
          '"rssi":-87,"snr":8.5}');
      expect(t.deviceId, 'SHIP_001');
      expect(t.timestamp, DateTime.utc(2026, 12, 14, 8));
      expect(t.receivedAt, _now);
      expect(t.batteryVoltage, 3.9);
      expect(t.rssi, -87);
      expect(t.isSos, isFalse);
    });

    test('status EMERGENCY or type SOS both mean SOS', () {
      expect(_parse('{"id":"A","lat":-8,"lng":111,"status":"EMERGENCY"}').isSos,
          isTrue);
      expect(
          _parse('{"id":"A","lat":-8,"lon":111,"type":"sos"}').isSos, isTrue);
    });

    test('epoch seconds and milliseconds timestamps', () {
      expect(
          _parse('{"id":"A","lat":-8,"lng":111,"timestamp":1766200000}')
              .timestamp,
          DateTime.fromMillisecondsSinceEpoch(1766200000000, isUtc: true));
      expect(
          _parse('{"id":"A","lat":-8,"lng":111,"timestamp":1766200000123}')
              .timestamp
              .millisecond,
          123);
    });
  });

  group('rejects packets that must not be plotted', () {
    for (final bad in [
      '',
      'GPS,TX01,-8.5',
      'HELLO,TX01,-8.5,111.7',
      'GPS,,-8.5,111.7',
      'GPS,TX01,abc,111.7',
      'GPS,TX01,0,0,0,0',
      'GPS,TX01,95,111.7',
      '{"id":"A"}',
      '{not json',
      '[1,2,3]',
    ]) {
      test('"$bad"', () {
        expect(() => _parse(bad), throwsA(isA<DevicePayloadException>()));
      });
    }
  });
}
