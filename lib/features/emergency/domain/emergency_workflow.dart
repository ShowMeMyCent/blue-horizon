import '../../../shared/models/app_user.dart';
import '../../../shared/models/emergency_event.dart';

class EmergencyWorkflowException implements Exception {
  const EmergencyWorkflowException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Operator workflow: Active → Acknowledged → Being handled → Resolved.
/// Resolving straight from Acknowledged is allowed (e.g. false alarm
/// confirmed by radio), skipping acknowledgement is not.
abstract final class EmergencyWorkflow {
  static List<EmergencyActionType> allowedActions(EmergencyStatus status) =>
      switch (status) {
        EmergencyStatus.active => const [EmergencyActionType.acknowledged],
        EmergencyStatus.acknowledged => const [
            EmergencyActionType.handling,
            EmergencyActionType.resolved,
          ],
        EmergencyStatus.handling => const [EmergencyActionType.resolved],
        EmergencyStatus.resolved => const [],
      };

  static EmergencyStatus targetStatus(EmergencyActionType action) =>
      switch (action) {
        EmergencyActionType.acknowledged => EmergencyStatus.acknowledged,
        EmergencyActionType.handling => EmergencyStatus.handling,
        EmergencyActionType.resolved => EmergencyStatus.resolved,
        _ =>
          throw ArgumentError.value(action, 'action', 'Not an operator action'),
      };

  /// Throws [EmergencyWorkflowException] when [operator] may not perform
  /// [action] on [event] in its current state.
  static void validate(
    EmergencyEvent event,
    EmergencyActionType action,
    AppUser operator, {
    String? note,
  }) {
    if (!operator.canHandleEmergencies) {
      throw const EmergencyWorkflowException(
        'Your role is not authorised to handle emergencies.',
      );
    }
    if (!allowedActions(event.status).contains(action)) {
      throw EmergencyWorkflowException(
        'Cannot "${action.label.toLowerCase()}" while the emergency is '
        '"${event.status.label.toLowerCase()}".',
      );
    }
    if (action == EmergencyActionType.resolved &&
        (note == null || note.trim().isEmpty)) {
      throw const EmergencyWorkflowException(
        'A resolution summary is required to resolve an emergency.',
      );
    }
  }

  /// Applies a validated operator action and records it in the audit trail.
  static EmergencyEvent apply(
    EmergencyEvent event,
    EmergencyActionType action, {
    required AppUser operator,
    required DateTime at,
    String? note,
  }) {
    validate(event, action, operator, note: note);
    final trimmed = note?.trim();
    return event.copyWith(
      status: targetStatus(action),
      updatedAt: at,
      actions: [
        ...event.actions,
        EmergencyAction(
          type: action,
          timestamp: at,
          operatorId: operator.id,
          operatorName: operator.name,
          note: trimmed == null || trimmed.isEmpty ? null : trimmed,
        ),
      ],
    );
  }
}
