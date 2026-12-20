import 'package:dio/dio.dart';

import '../../core/local_backend/local_maritime_backend.dart';
import '../../core/network/api_client.dart';
import '../models/ground_station.dart';
import 'system_status_repository.dart';

/// `GET /ground-stations` → `[{id, name, online, latitude, longitude, …}]`.
class GroundStationRemoteDataSource implements GroundStationDataSource {
  const GroundStationRemoteDataSource(this._dio);

  final Dio _dio;

  @override
  Future<List<GroundStationStatus>> fetchGroundStations() => guardApi(() async {
        final res = await _dio.get<List<dynamic>>('/ground-stations');
        return (res.data ?? const [])
            .map((j) => GroundStationStatus.fromJson(j as Map<String, dynamic>))
            .toList();
      });
}

class GroundStationLocalDataSource implements GroundStationDataSource {
  const GroundStationLocalDataSource(this._backend);

  final LocalMaritimeBackend _backend;

  @override
  Future<List<GroundStationStatus>> fetchGroundStations() =>
      _backend.fetchGroundStations();
}
