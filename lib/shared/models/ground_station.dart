import 'package:equatable/equatable.dart';

import '../../core/utils/geo.dart';

class GroundStationStatus extends Equatable {
  const GroundStationStatus({
    required this.id,
    required this.name,
    required this.online,
    required this.location,
    this.lastSeenAt,
    this.packetsLastHour,
  });

  factory GroundStationStatus.fromJson(Map<String, dynamic> json) {
    final lastSeen = json['last_seen_at'] as String?;
    return GroundStationStatus(
      id: json['id'] as String,
      name: json['name'] as String? ?? json['id'] as String,
      online: json['online'] as bool? ?? false,
      location: GeoPoint(
        (json['latitude'] as num?)?.toDouble() ?? 0,
        (json['longitude'] as num?)?.toDouble() ?? 0,
      ),
      lastSeenAt: lastSeen == null ? null : DateTime.parse(lastSeen).toUtc(),
      packetsLastHour: (json['packets_last_hour'] as num?)?.toInt(),
    );
  }

  final String id;
  final String name;
  final bool online;
  final GeoPoint location;
  final DateTime? lastSeenAt;
  final int? packetsLastHour;

  GroundStationStatus copyWith({
    bool? online,
    DateTime? lastSeenAt,
    int? packetsLastHour,
  }) =>
      GroundStationStatus(
        id: id,
        name: name,
        location: location,
        online: online ?? this.online,
        lastSeenAt: lastSeenAt ?? this.lastSeenAt,
        packetsLastHour: packetsLastHour ?? this.packetsLastHour,
      );

  @override
  List<Object?> get props =>
      [id, name, online, location, lastSeenAt, packetsLastHour];
}
