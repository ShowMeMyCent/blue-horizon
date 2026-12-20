import 'dart:async';

import '../../../core/realtime/realtime_gateway.dart';
import '../../../core/utils/message_deduplicator.dart';
import '../../../shared/models/telemetry.dart';
import '../../../shared/models/vessel.dart';
import '../domain/vessel_repository.dart';
import 'vessel_data_source.dart';

class VesselRepositoryImpl implements VesselRepository {
  VesselRepositoryImpl({
    required VesselDataSource dataSource,
    required RealtimeGateway gateway,
    MessageDeduplicator? deduplicator,
  })  : _dataSource = dataSource,
        _dedup = deduplicator ?? MessageDeduplicator() {
    _subscription = gateway.events.listen((event) {
      if (event is TelemetryReceived &&
          _dedup.register(event.telemetry.messageId)) {
        _updates.add(event.telemetry);
      }
    });
  }

  final VesselDataSource _dataSource;
  final MessageDeduplicator _dedup;
  final _updates = StreamController<Telemetry>.broadcast();
  late final StreamSubscription<RealtimeEvent> _subscription;

  @override
  Stream<Telemetry> get telemetryUpdates => _updates.stream;

  @override
  Future<List<VesselRecord>> loadFleet() async {
    final fleet = await _dataSource.fetchFleet();
    // Packets already reflected in the snapshot must not be replayed as new.
    for (final r in fleet) {
      final id = r.latest?.messageId;
      if (id != null) _dedup.register(id);
    }
    return fleet;
  }

  @override
  Future<List<Telemetry>> fetchHistory(
    String deviceId, {
    required DateTime from,
    required DateTime to,
  }) =>
      _dataSource.fetchHistory(deviceId, from, to);

  Future<void> dispose() async {
    await _subscription.cancel();
    await _updates.close();
  }
}
