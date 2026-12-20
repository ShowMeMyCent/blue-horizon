import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:blue_horizon/core/notifications/notification_service.dart';
import 'package:blue_horizon/core/realtime/realtime_gateway.dart';
import 'package:blue_horizon/features/emergency/domain/emergency_repository.dart';
import 'package:blue_horizon/features/emergency/domain/emergency_workflow.dart';
import 'package:blue_horizon/features/emergency/presentation/bloc/emergency_bloc.dart';
import 'package:blue_horizon/shared/models/app_user.dart';
import 'package:blue_horizon/shared/models/emergency_event.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/fixtures.dart';

class _MockRepo extends Mock implements EmergencyRepository {}

class _MockNotifications extends Mock implements NotificationService {}

void main() {
  late _MockRepo repo;
  late _MockNotifications notifications;
  late StreamController<EmergencyEvent> updates;

  setUpAll(() {
    registerFallbackValue(emergency());
    registerFallbackValue(EmergencyActionType.acknowledged);
    registerFallbackValue(operatorUser);
  });

  setUp(() {
    repo = _MockRepo();
    notifications = _MockNotifications();
    updates = StreamController<EmergencyEvent>.broadcast();
    when(() => repo.updates).thenAnswer((_) => updates.stream);
    when(() => repo.fetchEmergencies(since: any(named: 'since')))
        .thenAnswer((_) async => [emergency()]);
  });

  tearDown(() => updates.close());

  EmergencyBloc build({AppUser? user = operatorUser}) => EmergencyBloc(
        repository: repo,
        notifications: notifications,
        currentUser: () => user,
        linkStates: const Stream<RealtimeLinkState>.empty(),
        clock: () => t0,
      );

  blocTest<EmergencyBloc, EmergencyState>(
    'loads open emergencies',
    build: build,
    act: (b) => b.add(const EmergencyMonitoringStarted()),
    verify: (b) {
      expect(b.state.loadStatus, EmergencyLoadStatus.ready);
      expect(b.state.open.single.id, 'EMG-1');
    },
  );

  blocTest<EmergencyBloc, EmergencyState>(
    'a new SOS raises a notification exactly once',
    build: build,
    act: (b) async {
      b.add(const EmergencyMonitoringStarted());
      await Future<void>.delayed(Duration.zero);
      final sos = emergency(id: 'EMG-2', deviceId: 'SHIP_002');
      updates.add(sos);
      await Future<void>.delayed(Duration.zero);
      updates.add(sos.copyWith(
          updatedAt: t0.add(const Duration(minutes: 1)), packetCount: 2));
    },
    wait: const Duration(milliseconds: 10),
    verify: (b) {
      expect(b.state.open, hasLength(2));
      expect(b.state.events['EMG-2']!.packetCount, 2);
      verify(() => notifications.notifyEmergency(any())).called(1);
    },
  );

  blocTest<EmergencyBloc, EmergencyState>(
    'ignores out-of-order (older) updates',
    build: build,
    act: (b) async {
      b.add(const EmergencyMonitoringStarted());
      await Future<void>.delayed(Duration.zero);
      updates.add(emergency(
        status: EmergencyStatus.acknowledged,
        updatedAt: t0.add(const Duration(minutes: 5)),
      ));
      await Future<void>.delayed(Duration.zero);
      updates.add(emergency(updatedAt: t0.add(const Duration(minutes: 1))));
    },
    wait: const Duration(milliseconds: 10),
    verify: (b) =>
        expect(b.state.events['EMG-1']!.status, EmergencyStatus.acknowledged),
  );

  blocTest<EmergencyBloc, EmergencyState>(
    'operator action updates the event and reports success',
    build: () {
      when(() => repo.performAction(any(), any(),
              operator: any(named: 'operator'), note: any(named: 'note')))
          .thenAnswer((_) async => emergency(
                status: EmergencyStatus.acknowledged,
                updatedAt: t0.add(const Duration(minutes: 2)),
              ));
      return build();
    },
    act: (b) async {
      b.add(const EmergencyMonitoringStarted());
      await Future<void>.delayed(Duration.zero);
      b.add(const EmergencyActionRequested(
        emergencyId: 'EMG-1',
        action: EmergencyActionType.acknowledged,
      ));
    },
    wait: const Duration(milliseconds: 10),
    verify: (b) {
      expect(b.state.events['EMG-1']!.status, EmergencyStatus.acknowledged);
      expect(b.state.pendingActionId, isNull);
      expect(b.state.feedback?.isError, isFalse);
    },
  );

  blocTest<EmergencyBloc, EmergencyState>(
    'workflow violations surface as error feedback and keep the status',
    build: () {
      when(() => repo.performAction(any(), any(),
              operator: any(named: 'operator'), note: any(named: 'note')))
          .thenThrow(const EmergencyWorkflowException('Not allowed'));
      return build();
    },
    act: (b) async {
      b.add(const EmergencyMonitoringStarted());
      await Future<void>.delayed(Duration.zero);
      b.add(const EmergencyActionRequested(
        emergencyId: 'EMG-1',
        action: EmergencyActionType.resolved,
        note: 'x',
      ));
    },
    wait: const Duration(milliseconds: 10),
    verify: (b) {
      expect(b.state.events['EMG-1']!.status, EmergencyStatus.active);
      expect(b.state.feedback,
          const EmergencyFeedback('Not allowed', isError: true));
    },
  );
}
