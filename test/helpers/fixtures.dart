import 'package:blue_horizon/core/utils/geo.dart';
import 'package:blue_horizon/shared/models/app_user.dart';
import 'package:blue_horizon/shared/models/emergency_event.dart';
import 'package:blue_horizon/shared/models/telemetry.dart';
import 'package:blue_horizon/shared/models/vessel_status.dart';

final t0 = DateTime.utc(2026, 12, 14, 8);

const operatorUser = AppUser(
  id: 'op-1',
  name: 'Rina',
  email: 'rina@example.id',
  role: UserRole.operator,
);

const viewerUser = AppUser(
  id: 'view-1',
  name: 'Andi',
  email: 'andi@example.id',
  role: UserRole.viewer,
);

int _seq = 0;

Telemetry packet({
  String deviceId = 'SHIP_001',
  DateTime? at,
  bool sos = false,
  String? messageId,
  double lat = -8.5,
  double lon = 111.8,
}) {
  final time = at ?? t0;
  return Telemetry(
    messageId: messageId ?? 'm-${_seq++}',
    deviceId: deviceId,
    latitude: lat,
    longitude: lon,
    timestamp: time,
    receivedAt: time,
    reportedStatus:
        sos ? ReportedDeviceStatus.emergency : ReportedDeviceStatus.normal,
    messageType: sos ? TelemetryMessageType.sos : TelemetryMessageType.gps,
    batteryVoltage: 3.9,
    rssi: -90,
    snr: 6,
  );
}

EmergencyEvent emergency({
  String id = 'EMG-1',
  String deviceId = 'SHIP_001',
  EmergencyStatus status = EmergencyStatus.active,
  DateTime? updatedAt,
}) =>
    EmergencyEvent(
      id: id,
      deviceId: deviceId,
      vesselName: 'KM Test',
      sosTimestamp: t0,
      receivedAt: t0,
      sosPosition: const GeoPoint(-8.5, 111.8),
      lastKnownPosition: const GeoPoint(-8.5, 111.8),
      lastPacketAt: t0,
      status: status,
      updatedAt: updatedAt ?? t0,
      actions: [
        EmergencyAction(type: EmergencyActionType.sosReceived, timestamp: t0),
      ],
    );
