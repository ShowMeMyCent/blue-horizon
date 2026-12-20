import 'package:equatable/equatable.dart';

import '../../core/utils/geo.dart';

/// Lifecycle of an SOS event. Only an explicit operator action moves it
/// forward; telemetry never clears it.
enum EmergencyStatus {
  active,
  acknowledged,
  handling,
  resolved;

  static EmergencyStatus parse(String? raw) => EmergencyStatus.values
      .firstWhere((s) => s.name == raw?.toLowerCase(), orElse: () => active);

  bool get isOpen => this != resolved;

  String get label => switch (this) {
        active => 'Active SOS',
        acknowledged => 'Acknowledged',
        handling => 'Being handled',
        resolved => 'Resolved',
      };
}

enum EmergencyActionType {
  sosReceived,
  sosRepeated,
  positionUpdated,
  acknowledged,
  handling,
  resolved;

  static EmergencyActionType parse(String? raw) =>
      EmergencyActionType.values.firstWhere(
        (a) => a.name == raw,
        orElse: () => positionUpdated,
      );

  bool get isOperatorAction =>
      this == acknowledged || this == handling || this == resolved;

  String get label => switch (this) {
        sosReceived => 'SOS received',
        sosRepeated => 'SOS retransmission received',
        positionUpdated => 'Position update received',
        acknowledged => 'Alert acknowledged',
        handling => 'Marked as being handled',
        resolved => 'Emergency resolved',
      };
}

/// Audit-trail entry for an emergency.
class EmergencyAction extends Equatable {
  const EmergencyAction({
    required this.type,
    required this.timestamp,
    this.operatorId,
    this.operatorName,
    this.note,
  });

  factory EmergencyAction.fromJson(Map<String, dynamic> json) =>
      EmergencyAction(
        type: EmergencyActionType.parse(json['type'] as String?),
        timestamp: DateTime.parse(json['timestamp'] as String).toUtc(),
        operatorId: json['operator_id'] as String?,
        operatorName: json['operator_name'] as String?,
        note: json['note'] as String?,
      );

  final EmergencyActionType type;
  final DateTime timestamp;
  final String? operatorId;
  final String? operatorName;
  final String? note;

  Map<String, dynamic> toJson() => {
        'type': type.name,
        'timestamp': timestamp.toIso8601String(),
        'operator_id': operatorId,
        'operator_name': operatorName,
        'note': note,
      };

  @override
  List<Object?> get props => [type, timestamp, operatorId, operatorName, note];
}

class EmergencyEvent extends Equatable {
  const EmergencyEvent({
    required this.id,
    required this.deviceId,
    required this.vesselName,
    required this.sosTimestamp,
    required this.receivedAt,
    required this.sosPosition,
    required this.lastKnownPosition,
    required this.lastPacketAt,
    required this.status,
    required this.actions,
    required this.updatedAt,
    this.packetCount = 1,
    this.lastRssi,
    this.lastSnr,
    this.lastBatteryVoltage,
    this.groundStationId,
  });

  factory EmergencyEvent.fromJson(Map<String, dynamic> json) {
    GeoPoint point(String prefix) => GeoPoint(
          (json['${prefix}_latitude'] as num).toDouble(),
          (json['${prefix}_longitude'] as num).toDouble(),
        );
    DateTime time(String key) => DateTime.parse(json[key] as String).toUtc();
    return EmergencyEvent(
      id: json['id'] as String,
      deviceId: json['device_id'] as String,
      vesselName: json['vessel_name'] as String? ?? json['device_id'] as String,
      sosTimestamp: time('sos_timestamp'),
      receivedAt: time('received_at'),
      sosPosition: point('sos'),
      lastKnownPosition: point('last_known'),
      lastPacketAt: time('last_packet_at'),
      status: EmergencyStatus.parse(json['status'] as String?),
      actions: (json['actions'] as List<dynamic>? ?? const [])
          .map((a) => EmergencyAction.fromJson(a as Map<String, dynamic>))
          .toList(),
      updatedAt: time('updated_at'),
      packetCount: (json['packet_count'] as num?)?.toInt() ?? 1,
      lastRssi: (json['last_rssi'] as num?)?.toInt(),
      lastSnr: (json['last_snr'] as num?)?.toDouble(),
      lastBatteryVoltage: (json['last_battery_voltage'] as num?)?.toDouble(),
      groundStationId: json['ground_station_id'] as String?,
    );
  }

  final String id;
  final String deviceId;
  final String vesselName;

  /// Device time of the first SOS packet.
  final DateTime sosTimestamp;

  /// Backend reception time of the first SOS packet.
  final DateTime receivedAt;
  final GeoPoint sosPosition;
  final GeoPoint lastKnownPosition;
  final DateTime lastPacketAt;
  final EmergencyStatus status;
  final List<EmergencyAction> actions;
  final DateTime updatedAt;
  final int packetCount;
  final int? lastRssi;
  final double? lastSnr;
  final double? lastBatteryVoltage;
  final String? groundStationId;

  bool get isOpen => status.isOpen;

  EmergencyAction? lastActionOf(EmergencyActionType type) {
    for (final a in actions.reversed) {
      if (a.type == type) return a;
    }
    return null;
  }

  EmergencyEvent copyWith({
    GeoPoint? lastKnownPosition,
    DateTime? lastPacketAt,
    EmergencyStatus? status,
    List<EmergencyAction>? actions,
    DateTime? updatedAt,
    int? packetCount,
    int? lastRssi,
    double? lastSnr,
    double? lastBatteryVoltage,
    String? groundStationId,
  }) =>
      EmergencyEvent(
        id: id,
        deviceId: deviceId,
        vesselName: vesselName,
        sosTimestamp: sosTimestamp,
        receivedAt: receivedAt,
        sosPosition: sosPosition,
        lastKnownPosition: lastKnownPosition ?? this.lastKnownPosition,
        lastPacketAt: lastPacketAt ?? this.lastPacketAt,
        status: status ?? this.status,
        actions: actions ?? this.actions,
        updatedAt: updatedAt ?? this.updatedAt,
        packetCount: packetCount ?? this.packetCount,
        lastRssi: lastRssi ?? this.lastRssi,
        lastSnr: lastSnr ?? this.lastSnr,
        lastBatteryVoltage: lastBatteryVoltage ?? this.lastBatteryVoltage,
        groundStationId: groundStationId ?? this.groundStationId,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'device_id': deviceId,
        'vessel_name': vesselName,
        'sos_timestamp': sosTimestamp.toIso8601String(),
        'received_at': receivedAt.toIso8601String(),
        'sos_latitude': sosPosition.latitude,
        'sos_longitude': sosPosition.longitude,
        'last_known_latitude': lastKnownPosition.latitude,
        'last_known_longitude': lastKnownPosition.longitude,
        'last_packet_at': lastPacketAt.toIso8601String(),
        'status': status.name,
        'actions': actions.map((a) => a.toJson()).toList(),
        'updated_at': updatedAt.toIso8601String(),
        'packet_count': packetCount,
        'last_rssi': lastRssi,
        'last_snr': lastSnr,
        'last_battery_voltage': lastBatteryVoltage,
        'ground_station_id': groundStationId,
      };

  @override
  List<Object?> get props => [
        id,
        deviceId,
        vesselName,
        sosTimestamp,
        receivedAt,
        sosPosition,
        lastKnownPosition,
        lastPacketAt,
        status,
        actions,
        updatedAt,
        packetCount,
        lastRssi,
        lastSnr,
        lastBatteryVoltage,
        groundStationId,
      ];
}
