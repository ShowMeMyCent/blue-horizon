part of 'emergency_bloc.dart';

sealed class EmergencyBlocEvent {
  const EmergencyBlocEvent();
}

class EmergencyMonitoringStarted extends EmergencyBlocEvent {
  const EmergencyMonitoringStarted();
}

class EmergencyRefreshRequested extends EmergencyBlocEvent {
  const EmergencyRefreshRequested();
}

class EmergencyActionRequested extends EmergencyBlocEvent {
  const EmergencyActionRequested({
    required this.emergencyId,
    required this.action,
    this.note,
  });

  final String emergencyId;
  final EmergencyActionType action;
  final String? note;
}

class EmergencyFeedbackDismissed extends EmergencyBlocEvent {
  const EmergencyFeedbackDismissed();
}

class _EmergencyUpdated extends EmergencyBlocEvent {
  const _EmergencyUpdated(this.event);
  final EmergencyEvent event;
}
