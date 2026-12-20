import '../../../shared/models/app_user.dart';
import '../../../shared/models/emergency_event.dart';

abstract class EmergencyRepository {
  /// Open emergencies plus closed ones that started within [since].
  Future<List<EmergencyEvent>> fetchEmergencies({DateTime? since});

  /// Created or changed emergency records pushed in realtime.
  Stream<EmergencyEvent> get updates;

  /// Records an operator action. Validated locally first and confirmed by
  /// the backend, which is the authority for the audit trail.
  Future<EmergencyEvent> performAction(
    EmergencyEvent event,
    EmergencyActionType action, {
    required AppUser operator,
    String? note,
  });
}
