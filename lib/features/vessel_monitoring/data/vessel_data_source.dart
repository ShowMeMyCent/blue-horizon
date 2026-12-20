import 'package:dio/dio.dart';

import '../../../core/local_backend/local_maritime_backend.dart';
import '../../../core/network/api_client.dart';
import '../../../shared/models/telemetry.dart';
import '../../../shared/models/vessel.dart';

abstract class VesselDataSource {
  Future<List<VesselRecord>> fetchFleet();
  Future<List<Telemetry>> fetchHistory(
    String deviceId,
    DateTime from,
    DateTime to,
  );
}

/// REST contract:
/// - `GET /vessels` → `[{device_id, name, …, latest_telemetry: {…}}]`
/// - `GET /vessels/{id}/telemetry?from=&to=` → `[telemetry]`
class VesselRemoteDataSource implements VesselDataSource {
  const VesselRemoteDataSource(this._dio);

  final Dio _dio;

  @override
  Future<List<VesselRecord>> fetchFleet() => guardApi(() async {
        final res = await _dio.get<List<dynamic>>('/vessels');
        return (res.data ?? const [])
            .map((j) => VesselRecord.fromJson(j as Map<String, dynamic>))
            .toList();
      });

  @override
  Future<List<Telemetry>> fetchHistory(
    String deviceId,
    DateTime from,
    DateTime to,
  ) =>
      guardApi(() async {
        final res = await _dio.get<List<dynamic>>(
          '/vessels/${Uri.encodeComponent(deviceId)}/telemetry',
          queryParameters: {
            'from': from.toUtc().toIso8601String(),
            'to': to.toUtc().toIso8601String(),
          },
        );
        return (res.data ?? const [])
            .map((j) => Telemetry.fromJson(j as Map<String, dynamic>))
            .toList()
          ..sort((a, b) => a.receivedAt.compareTo(b.receivedAt));
      });
}

class VesselLocalDataSource implements VesselDataSource {
  const VesselLocalDataSource(this._backend);

  final LocalMaritimeBackend _backend;

  @override
  Future<List<VesselRecord>> fetchFleet() => _backend.fetchFleet();

  @override
  Future<List<Telemetry>> fetchHistory(
    String deviceId,
    DateTime from,
    DateTime to,
  ) =>
      _backend.fetchHistory(deviceId, from, to);
}
