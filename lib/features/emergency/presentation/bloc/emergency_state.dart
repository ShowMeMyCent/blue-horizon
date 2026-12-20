part of 'emergency_bloc.dart';

enum EmergencyLoadStatus { initial, loading, ready, failure }

class EmergencyFeedback extends Equatable {
  const EmergencyFeedback(this.message, {required this.isError});

  final String message;
  final bool isError;

  @override
  List<Object> get props => [message, isError];
}

class EmergencyState extends Equatable {
  const EmergencyState({
    this.loadStatus = EmergencyLoadStatus.initial,
    this.events = const {},
    this.pendingActionId,
    this.feedback,
    this.error,
  });

  final EmergencyLoadStatus loadStatus;
  final Map<String, EmergencyEvent> events;

  /// Emergency whose operator action is being submitted.
  final String? pendingActionId;
  final EmergencyFeedback? feedback;
  final String? error;

  /// Open emergencies: unacknowledged first, then newest.
  List<EmergencyEvent> get open => events.values.where((e) => e.isOpen).toList()
    ..sort((a, b) {
      final s = a.status.index.compareTo(b.status.index);
      return s != 0 ? s : b.receivedAt.compareTo(a.receivedAt);
    });

  /// Resolved emergencies, newest first.
  List<EmergencyEvent> get history =>
      events.values.where((e) => !e.isOpen).toList()
        ..sort((a, b) => b.receivedAt.compareTo(a.receivedAt));

  int get unacknowledgedCount =>
      events.values.where((e) => e.status == EmergencyStatus.active).length;

  EmergencyEvent? openFor(String deviceId) =>
      open.where((e) => e.deviceId == deviceId).firstOrNull;

  EmergencyState copyWith({
    EmergencyLoadStatus? loadStatus,
    Map<String, EmergencyEvent>? events,
    String? Function()? pendingActionId,
    EmergencyFeedback? Function()? feedback,
    String? Function()? error,
  }) =>
      EmergencyState(
        loadStatus: loadStatus ?? this.loadStatus,
        events: events ?? this.events,
        pendingActionId:
            pendingActionId != null ? pendingActionId() : this.pendingActionId,
        feedback: feedback != null ? feedback() : this.feedback,
        error: error != null ? error() : this.error,
      );

  @override
  List<Object?> get props =>
      [loadStatus, events, pendingActionId, feedback, error];
}
