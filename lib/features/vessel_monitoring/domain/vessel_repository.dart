import '../../../shared/models/telemetry.dart';
import '../../../shared/models/vessel.dart';

abstract class VesselRepository {
  /// Registered vessels with their latest packet.
  Future<List<VesselRecord>> loadFleet();

  /// Live packets, deduplicated by message id.
  Stream<Telemetry> get telemetryUpdates;

  /// Packets received for [deviceId] between [from] and [to], oldest first.
  Future<List<Telemetry>> fetchHistory(
    String deviceId, {
    required DateTime from,
    required DateTime to,
  });
}
