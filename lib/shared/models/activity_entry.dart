import 'package:equatable/equatable.dart';

enum ActivityKind { gpsReport, sos, emergencyUpdate, statusChange }

/// One line in the "recent activity" feed.
class ActivityEntry extends Equatable {
  const ActivityEntry({
    required this.id,
    required this.kind,
    required this.timestamp,
    required this.deviceId,
    required this.vesselName,
    required this.message,
  });

  final String id;
  final ActivityKind kind;
  final DateTime timestamp;
  final String deviceId;
  final String vesselName;
  final String message;

  @override
  List<Object> get props =>
      [id, kind, timestamp, deviceId, vesselName, message];
}
