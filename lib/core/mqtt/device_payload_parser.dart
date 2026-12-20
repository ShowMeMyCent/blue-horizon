import 'dart:convert';

import '../../shared/models/telemetry.dart';
import '../../shared/models/vessel_status.dart';

class DevicePayloadException implements Exception {
  const DevicePayloadException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Parses packets published by the Ground Station receiver.
///
/// Accepted formats:
/// - **CSV** (as sent by the LoRa transmitter firmware):
///   `TYPE,ID,LAT,LNG[,SATELLITES[,ALTITUDE_M[,RSSI[,SNR]]]]`, where TYPE is
///   `GPS` or `SOS`, e.g. `GPS,TX01,-8.512345,111.789012,9,12.40`. RSSI/SNR
///   can only be measured by the receiver, which may append them.
/// - **JSON** as in the BlueHorizon spec (`device_id`, `latitude`,
///   `longitude`, `timestamp`, `status`, `message_type`, `battery_voltage`,
///   `rssi`, `snr`), with common short aliases (`id`, `lat`, `lng`/`lon`).
///
/// Packets without a usable GPS fix are rejected rather than plotted.
abstract final class DevicePayloadParser {
  static Telemetry parse(String payload, {required DateTime receivedAt}) {
    final text = payload.trim();
    if (text.isEmpty) throw const DevicePayloadException('Empty payload.');
    return text.startsWith('{')
        ? _fromJson(text, receivedAt)
        : _fromCsv(text, receivedAt);
  }

  static Telemetry _fromCsv(String text, DateTime receivedAt) {
    final f = text.split(',').map((s) => s.trim()).toList();
    if (f.length < 4) {
      throw DevicePayloadException('Expected TYPE,ID,LAT,LNG — got "$text".');
    }
    final type = f[0].toUpperCase();
    if (type != 'GPS' && type != 'SOS') {
      throw DevicePayloadException('Unknown packet type "${f[0]}".');
    }
    String? at(int i) => i < f.length && f[i].isNotEmpty ? f[i] : null;
    return _build(
      deviceId: f[1],
      lat: double.tryParse(f[2]),
      lon: double.tryParse(f[3]),
      sos: type == 'SOS',
      receivedAt: receivedAt,
      satellites: int.tryParse(at(4) ?? ''),
      altitude: double.tryParse(at(5) ?? ''),
      rssi: double.tryParse(at(6) ?? '')?.round(),
      snr: double.tryParse(at(7) ?? ''),
    );
  }

  static Telemetry _fromJson(String text, DateTime receivedAt) {
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException {
      throw const DevicePayloadException('Malformed JSON.');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const DevicePayloadException('JSON payload must be an object.');
    }
    final j = decoded;
    Object? pick(List<String> keys) {
      for (final k in keys) {
        if (j[k] != null) return j[k];
      }
      return null;
    }

    double? num_(List<String> keys) {
      final v = pick(keys);
      return v is num ? v.toDouble() : double.tryParse('${v ?? ''}');
    }

    final type = '${pick(['message_type', 'type']) ?? 'GPS'}'.toUpperCase();
    final status = ReportedDeviceStatus.parse(pick(['status']) as String?);
    return _build(
      deviceId: '${pick(['device_id', 'id', 'transmitter_id']) ?? ''}',
      lat: num_(['latitude', 'lat']),
      lon: num_(['longitude', 'lng', 'lon']),
      sos: type == 'SOS' || status == ReportedDeviceStatus.emergency,
      receivedAt: receivedAt,
      timestamp: _time(pick(['timestamp', 'time'])),
      messageId: pick(['message_id']) as String?,
      battery: num_(['battery_voltage', 'battery']),
      rssi: num_(['rssi'])?.round(),
      snr: num_(['snr']),
      satellites: num_(['satellites', 'sats'])?.round(),
      altitude: num_(['altitude', 'alt']),
    );
  }

  /// ISO-8601 string, or epoch seconds / milliseconds.
  static DateTime? _time(Object? raw) {
    if (raw is num) {
      final ms = raw > 1e12 ? raw.toInt() : (raw * 1000).toInt();
      return DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
    }
    if (raw is String && raw.isNotEmpty) {
      final t = DateTime.tryParse(raw);
      if (t == null) return null;
      // A timestamp without zone information is taken as UTC.
      return t.isUtc || raw.endsWith('Z') || raw.contains('+')
          ? t.toUtc()
          : DateTime.utc(t.year, t.month, t.day, t.hour, t.minute, t.second,
              t.millisecond);
    }
    return null;
  }

  static Telemetry _build({
    required String deviceId,
    required double? lat,
    required double? lon,
    required bool sos,
    required DateTime receivedAt,
    DateTime? timestamp,
    String? messageId,
    double? battery,
    int? rssi,
    double? snr,
    int? satellites,
    double? altitude,
  }) {
    final id = deviceId.trim();
    if (id.isEmpty) throw const DevicePayloadException('Missing device id.');
    if (lat == null || lon == null) {
      throw DevicePayloadException('Missing or invalid coordinates for $id.');
    }
    if (lat.abs() > 90 || lon.abs() > 180) {
      throw DevicePayloadException('Coordinates out of range for $id.');
    }
    if (lat == 0 && lon == 0) {
      throw DevicePayloadException('No GPS fix from $id (0,0).');
    }
    final type = sos ? TelemetryMessageType.sos : TelemetryMessageType.gps;
    final fix = timestamp ?? receivedAt;
    return Telemetry(
      // Without a device message id, identical content within the same second
      // is treated as one packet (MQTT / Ground Station redelivery).
      messageId: messageId ??
          '$id|${type.wireValue}|$lat|$lon|'
              '${fix.millisecondsSinceEpoch ~/ 1000}',
      deviceId: id,
      latitude: lat,
      longitude: lon,
      timestamp: fix,
      receivedAt: receivedAt,
      reportedStatus:
          sos ? ReportedDeviceStatus.emergency : ReportedDeviceStatus.normal,
      messageType: type,
      batteryVoltage: battery,
      rssi: rssi,
      snr: snr,
      satellites: satellites,
      altitudeM: altitude,
    );
  }
}
