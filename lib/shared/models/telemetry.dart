import 'package:equatable/equatable.dart';

import '../../core/utils/geo.dart';
import 'vessel_status.dart';

enum TelemetryMessageType {
  gps,
  sos;

  static TelemetryMessageType parse(String? raw) =>
      raw?.toUpperCase() == 'SOS' ? sos : gps;

  String get wireValue => name.toUpperCase();

  String get label => switch (this) {
        gps => 'GPS report',
        sos => 'SOS packet',
      };
}

/// One packet received from a vessel transmitter via the Ground Station.
class Telemetry extends Equatable {
  const Telemetry({
    required this.messageId,
    required this.deviceId,
    required this.latitude,
    required this.longitude,
    required this.timestamp,
    required this.receivedAt,
    required this.reportedStatus,
    required this.messageType,
    this.batteryVoltage,
    this.rssi,
    this.snr,
    this.groundStationId,
    this.satellites,
    this.altitudeM,
  });

  factory Telemetry.fromJson(Map<String, dynamic> json) {
    final deviceId = json['device_id'] as String;
    final timestamp = DateTime.parse(json['timestamp'] as String).toUtc();
    final type = TelemetryMessageType.parse(json['message_type'] as String?);
    final received = json['received_at'] as String?;
    return Telemetry(
      // Packets without an id fall back to a content key so retransmissions
      // of the same packet still deduplicate.
      messageId: json['message_id'] as String? ??
          '$deviceId|${timestamp.toIso8601String()}|${type.wireValue}',
      deviceId: deviceId,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      timestamp: timestamp,
      receivedAt:
          received == null ? timestamp : DateTime.parse(received).toUtc(),
      reportedStatus: ReportedDeviceStatus.parse(json['status'] as String?),
      messageType: type,
      batteryVoltage: (json['battery_voltage'] as num?)?.toDouble(),
      rssi: (json['rssi'] as num?)?.toInt(),
      snr: (json['snr'] as num?)?.toDouble(),
      groundStationId: json['ground_station_id'] as String?,
      satellites: (json['satellites'] as num?)?.toInt(),
      altitudeM: (json['altitude'] as num?)?.toDouble(),
    );
  }

  final String messageId;
  final String deviceId;
  final double latitude;
  final double longitude;

  /// Device (GPS fix) time.
  final DateTime timestamp;

  /// Time the backend received the packet. Status thresholds use this.
  final DateTime receivedAt;
  final ReportedDeviceStatus reportedStatus;
  final TelemetryMessageType messageType;
  final double? batteryVoltage;
  final int? rssi;
  final double? snr;
  final String? groundStationId;

  /// GPS satellites in the fix, when the transmitter reports it.
  final int? satellites;

  /// GPS altitude in metres, when reported.
  final double? altitudeM;

  GeoPoint get position => GeoPoint(latitude, longitude);

  bool get isSos =>
      messageType == TelemetryMessageType.sos ||
      reportedStatus == ReportedDeviceStatus.emergency;

  Map<String, dynamic> toJson() => {
        'message_id': messageId,
        'device_id': deviceId,
        'latitude': latitude,
        'longitude': longitude,
        'timestamp': timestamp.toIso8601String(),
        'received_at': receivedAt.toIso8601String(),
        'status': reportedStatus.wireValue,
        'message_type': messageType.wireValue,
        'battery_voltage': batteryVoltage,
        'rssi': rssi,
        'snr': snr,
        'ground_station_id': groundStationId,
        'satellites': satellites,
        'altitude': altitudeM,
      };

  @override
  List<Object?> get props => [
        messageId,
        deviceId,
        latitude,
        longitude,
        timestamp,
        receivedAt,
        reportedStatus,
        messageType,
        batteryVoltage,
        rssi,
        snr,
        groundStationId,
        satellites,
        altitudeM,
      ];
}
