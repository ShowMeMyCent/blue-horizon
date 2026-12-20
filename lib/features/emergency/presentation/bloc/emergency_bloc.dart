import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/notifications/notification_service.dart';
import '../../../../core/realtime/realtime_gateway.dart';
import '../../../../core/utils/clock.dart';
import '../../../../shared/models/app_user.dart';
import '../../../../shared/models/emergency_event.dart';
import '../../domain/emergency_repository.dart';
import '../../domain/emergency_workflow.dart';

part 'emergency_event.dart';
part 'emergency_state.dart';

/// Active SOS alerts, emergency history and the operator workflow.
class EmergencyBloc extends Bloc<EmergencyBlocEvent, EmergencyState> {
  EmergencyBloc({
    required EmergencyRepository repository,
    required NotificationService notifications,
    required AppUser? Function() currentUser,
    required Stream<RealtimeLinkState> linkStates,
    Clock clock = systemClock,
    this.historyWindow = const Duration(days: 30),
  })  : _repository = repository,
        _notifications = notifications,
        _currentUser = currentUser,
        _linkStates = linkStates,
        _clock = clock,
        super(const EmergencyState()) {
    on<EmergencyMonitoringStarted>(_onStarted);
    on<EmergencyRefreshRequested>(_onRefresh);
    on<_EmergencyUpdated>(_onUpdated);
    on<EmergencyActionRequested>(_onAction);
    on<EmergencyFeedbackDismissed>(
        (e, emit) => emit(state.copyWith(feedback: () => null)));
  }

  final EmergencyRepository _repository;
  final NotificationService _notifications;
  final AppUser? Function() _currentUser;
  final Stream<RealtimeLinkState> _linkStates;
  final Clock _clock;
  final Duration historyWindow;
  final _subscriptions = <StreamSubscription<Object?>>[];

  Future<void> _onStarted(
    EmergencyMonitoringStarted event,
    Emitter<EmergencyState> emit,
  ) async {
    if (_subscriptions.isEmpty) {
      _subscriptions
        ..add(_repository.updates.listen((e) => add(_EmergencyUpdated(e))))
        ..add(_linkStates.listen((s) {
          // Resync after reconnect: MQTT delivery alone is not trusted.
          if (s == RealtimeLinkState.connected &&
              state.loadStatus == EmergencyLoadStatus.ready) {
            add(const EmergencyRefreshRequested());
          }
        }));
    }
    await _load(emit);
  }

  Future<void> _onRefresh(
    EmergencyRefreshRequested event,
    Emitter<EmergencyState> emit,
  ) =>
      _load(emit, silent: true);

  Future<void> _load(Emitter<EmergencyState> emit,
      {bool silent = false}) async {
    if (!silent) {
      emit(state.copyWith(loadStatus: EmergencyLoadStatus.loading));
    }
    try {
      final list = await _repository.fetchEmergencies(
        since: _clock().subtract(historyWindow),
      );
      final merged = {...state.events};
      for (final e in list) {
        final known = merged[e.id];
        if (known == null || !e.updatedAt.isBefore(known.updatedAt)) {
          merged[e.id] = e;
        }
      }
      emit(state.copyWith(
        loadStatus: EmergencyLoadStatus.ready,
        events: merged,
        error: () => null,
      ));
    } on Object catch (e) {
      if (silent && state.loadStatus == EmergencyLoadStatus.ready) return;
      emit(state.copyWith(
        loadStatus: EmergencyLoadStatus.failure,
        error: () => 'Could not load emergencies. $e',
      ));
    }
  }

  void _onUpdated(_EmergencyUpdated event, Emitter<EmergencyState> emit) {
    final incoming = event.event;
    final known = state.events[incoming.id];
    // Out-of-order delivery must not roll an event back.
    if (known != null && incoming.updatedAt.isBefore(known.updatedAt)) return;
    emit(state.copyWith(events: {...state.events, incoming.id: incoming}));
    if (known == null && incoming.isOpen) {
      _notifications.notifyEmergency(incoming);
    }
  }

  Future<void> _onAction(
    EmergencyActionRequested event,
    Emitter<EmergencyState> emit,
  ) async {
    final user = _currentUser();
    final target = state.events[event.emergencyId];
    if (user == null || target == null) return;
    emit(state.copyWith(pendingActionId: () => target.id));
    try {
      final updated = await _repository.performAction(
        target,
        event.action,
        operator: user,
        note: event.note,
      );
      final current = state.events[updated.id];
      final newest =
          current != null && current.updatedAt.isAfter(updated.updatedAt)
              ? current
              : updated;
      emit(state.copyWith(
        events: {...state.events, updated.id: newest},
        pendingActionId: () => null,
        feedback: () => EmergencyFeedback(
          '${event.action.label} — ${target.vesselName}',
          isError: false,
        ),
      ));
    } on EmergencyWorkflowException catch (e) {
      emit(state.copyWith(
        pendingActionId: () => null,
        feedback: () => EmergencyFeedback(e.message, isError: true),
      ));
    } on Object catch (e) {
      emit(state.copyWith(
        pendingActionId: () => null,
        feedback: () => EmergencyFeedback(
          'Action not recorded: $e. Please retry.',
          isError: true,
        ),
      ));
    }
  }

  @override
  Future<void> close() async {
    for (final s in _subscriptions) {
      await s.cancel();
    }
    return super.close();
  }
}
