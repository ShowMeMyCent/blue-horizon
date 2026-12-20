import 'dart:async';

import '../../core/realtime/realtime_gateway.dart';
import '../models/ground_station.dart';

abstract class GroundStationDataSource {
  Future<List<GroundStationStatus>> fetchGroundStations();
}

/// Backend link state and Ground Station connectivity.
class SystemStatusRepository {
  SystemStatusRepository({
    required RealtimeGateway gateway,
    required GroundStationDataSource dataSource,
  })  : _gateway = gateway,
        _dataSource = dataSource;

  final RealtimeGateway _gateway;
  final GroundStationDataSource _dataSource;

  Stream<RealtimeLinkState> get linkStates => _gateway.linkStates;
  RealtimeLinkState get linkState => _gateway.linkState;

  Stream<GroundStationStatus> get groundStationUpdates => _gateway.events
      .where((e) => e is GroundStationChanged)
      .map((e) => (e as GroundStationChanged).status);

  Future<List<GroundStationStatus>> fetchGroundStations() =>
      _dataSource.fetchGroundStations();

  Future<void> connect() => _gateway.connect();

  Future<void> reconnect() async {
    await _gateway.disconnect();
    await _gateway.connect();
  }
}
