import 'package:dio/dio.dart';

import '../../../core/local_backend/local_maritime_backend.dart';
import '../../../core/network/api_client.dart';
import '../../../shared/models/app_user.dart';
import '../../../shared/models/emergency_event.dart';

abstract class EmergencyDataSource {
  Future<List<EmergencyEvent>> fetchEmergencies({DateTime? since});

  /// [clientActionId] makes the request idempotent so a retry after a
  /// timeout cannot record the same action twice.
  Future<EmergencyEvent> submitAction(
    String emergencyId,
    EmergencyActionType action, {
    required AppUser operator,
    required String clientActionId,
    String? note,
  });
}

/// REST contract:
/// - `GET /emergencies?since=` → `[emergency]` (open ones always included)
/// - `POST /emergencies/{id}/actions` `{action, note, client_action_id}` →
///   updated emergency. The operator identity comes from the bearer token.
class EmergencyRemoteDataSource implements EmergencyDataSource {
  const EmergencyRemoteDataSource(this._dio);

  final Dio _dio;

  @override
  Future<List<EmergencyEvent>> fetchEmergencies({DateTime? since}) =>
      guardApi(() async {
        final res = await _dio.get<List<dynamic>>(
          '/emergencies',
          queryParameters: {
            if (since != null) 'since': since.toUtc().toIso8601String(),
          },
        );
        return (res.data ?? const [])
            .map((j) => EmergencyEvent.fromJson(j as Map<String, dynamic>))
            .toList();
      });

  @override
  Future<EmergencyEvent> submitAction(
    String emergencyId,
    EmergencyActionType action, {
    required AppUser operator,
    required String clientActionId,
    String? note,
  }) =>
      guardApi(() async {
        final res = await _dio.post<Map<String, dynamic>>(
          '/emergencies/${Uri.encodeComponent(emergencyId)}/actions',
          data: {
            'action': action.name,
            'note': note,
            'client_action_id': clientActionId,
          },
        );
        return EmergencyEvent.fromJson(res.data!);
      });
}

class EmergencyLocalDataSource implements EmergencyDataSource {
  const EmergencyLocalDataSource(this._backend);

  final LocalMaritimeBackend _backend;

  @override
  Future<List<EmergencyEvent>> fetchEmergencies({DateTime? since}) =>
      _backend.fetchEmergencies(since: since);

  @override
  Future<EmergencyEvent> submitAction(
    String emergencyId,
    EmergencyActionType action, {
    required AppUser operator,
    required String clientActionId,
    String? note,
  }) =>
      _backend.applyEmergencyAction(
        emergencyId,
        action,
        operator: operator,
        note: note,
      );
}
