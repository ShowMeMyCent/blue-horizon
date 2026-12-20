import '../../../shared/models/emergency_event.dart';
import '../../../shared/models/telemetry.dart';

/// Server-side rule for turning packets into emergency records. The real
/// backend owns this; the simulator uses the same rule so behaviour matches.
class EmergencyPacketProcessor {
  const EmergencyPacketProcessor();

  /// Returns the new or updated event, or `null` when [packet] does not
  /// affect emergencies.
  ///
  /// - SOS with no open event → new ACTIVE event.
  /// - SOS with an open event → retransmission/update recorded on that event.
  /// - Normal GPS with an open event → last known position updated; the
  ///   status is NOT cleared (only an operator can resolve).
  EmergencyEvent? process(
    Telemetry packet, {
    required EmergencyEvent? openEvent,
    required String vesselName,
    required String Function() newId,
  }) {
    if (openEvent == null) {
      if (!packet.isSos) return null;
      return EmergencyEvent(
        id: newId(),
        deviceId: packet.deviceId,
        vesselName: vesselName,
        sosTimestamp: packet.timestamp,
        receivedAt: packet.receivedAt,
        sosPosition: packet.position,
        lastKnownPosition: packet.position,
        lastPacketAt: packet.receivedAt,
        status: EmergencyStatus.active,
        updatedAt: packet.receivedAt,
        lastRssi: packet.rssi,
        lastSnr: packet.snr,
        lastBatteryVoltage: packet.batteryVoltage,
        groundStationId: packet.groundStationId,
        actions: [
          EmergencyAction(
            type: EmergencyActionType.sosReceived,
            timestamp: packet.receivedAt,
          ),
        ],
      );
    }

    return openEvent.copyWith(
      lastKnownPosition: packet.position,
      lastPacketAt: packet.receivedAt,
      updatedAt: packet.receivedAt,
      packetCount: openEvent.packetCount + (packet.isSos ? 1 : 0),
      lastRssi: packet.rssi,
      lastSnr: packet.snr,
      lastBatteryVoltage: packet.batteryVoltage,
      groundStationId: packet.groundStationId,
      actions: [
        ...openEvent.actions,
        EmergencyAction(
          type: packet.isSos
              ? EmergencyActionType.sosRepeated
              : EmergencyActionType.positionUpdated,
          timestamp: packet.receivedAt,
        ),
      ],
    );
  }
}
