import 'package:equatable/equatable.dart';

import '../../core/utils/geo.dart';
import 'telemetry.dart';
import 'vessel_status.dart';

/// Registry information about a fishing vessel and its transmitter.
class Vessel extends Equatable {
  const Vessel({
    required this.deviceId,
    required this.name,
    required this.registrationNumber,
    required this.homePort,
    required this.ownerName,
  });

  factory Vessel.fromJson(Map<String, dynamic> json) => Vessel(
        deviceId: json['device_id'] as String,
        name: json['name'] as String? ?? json['device_id'] as String,
        registrationNumber: json['registration_number'] as String? ?? '—',
        homePort: json['home_port'] as String? ?? '—',
        ownerName: json['owner_name'] as String? ?? '—',
      );

  final String deviceId;
  final String name;
  final String registrationNumber;
  final String homePort;
  final String ownerName;

  @override
  List<Object> get props =>
      [deviceId, name, registrationNumber, homePort, ownerName];
}

/// A vessel as delivered by the backend, with its most recent packet.
class VesselRecord {
  const VesselRecord({required this.vessel, this.latest});

  factory VesselRecord.fromJson(Map<String, dynamic> json) {
    final latest = json['latest_telemetry'];
    return VesselRecord(
      vessel: Vessel.fromJson(json),
      latest:
          latest is Map<String, dynamic> ? Telemetry.fromJson(latest) : null,
    );
  }

  final Vessel vessel;
  final Telemetry? latest;
}

/// A vessel together with its evaluated operational status.
class TrackedVessel extends Equatable {
  const TrackedVessel({
    required this.vessel,
    required this.status,
    this.latest,
    this.activeEmergencyId,
    this.nextReportDueAt,
  });

  final Vessel vessel;
  final VesselStatus status;

  /// Latest packet of any type. `null` when the vessel never reported.
  final Telemetry? latest;
  final String? activeEmergencyId;

  /// When the next scheduled report is expected (last report + interval).
  final DateTime? nextReportDueAt;

  String get id => vessel.deviceId;
  String get name => vessel.name;
  GeoPoint? get position => latest?.position;

  @override
  List<Object?> get props =>
      [vessel, status, latest, activeEmergencyId, nextReportDueAt];
}
