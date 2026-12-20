import 'package:blue_horizon/core/realtime/realtime_gateway.dart';
import 'package:blue_horizon/features/emergency/data/emergency_data_source.dart';
import 'package:blue_horizon/features/emergency/data/emergency_repository_impl.dart';
import 'package:blue_horizon/features/emergency/domain/emergency_workflow.dart';
import 'package:blue_horizon/features/vessel_monitoring/data/vessel_data_source.dart';
import 'package:blue_horizon/features/vessel_monitoring/data/vessel_repository_impl.dart';
import 'package:blue_horizon/shared/models/emergency_event.dart';
import 'package:blue_horizon/shared/models/telemetry.dart';
import 'package:blue_horizon/shared/models/vessel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/fakes.dart';
import '../../helpers/fixtures.dart';

class _MockVesselSource extends Mock implements VesselDataSource {}

class _MockEmergencySource extends Mock implements EmergencyDataSource {}

void main() {
  setUpAll(() => registerFallbackValue(EmergencyActionType.acknowledged));

  group('VesselRepositoryImpl', () {
    late FakeGateway gateway;
    late _MockVesselSource source;
    late VesselRepositoryImpl repo;

    setUp(() {
      gateway = FakeGateway();
      source = _MockVesselSource();
      repo = VesselRepositoryImpl(dataSource: source, gateway: gateway);
    });

    test('drops retransmitted packets with the same message id', () async {
      final received = <Telemetry>[];
      repo.telemetryUpdates.listen(received.add);
      final p = packet(sos: true, messageId: 'dup-1');
      gateway
        ..emit(TelemetryReceived(p))
        ..emit(TelemetryReceived(p))
        ..emit(TelemetryReceived(packet(messageId: 'other')));
      await Future<void>.delayed(Duration.zero);
      expect(received.map((t) => t.messageId), ['dup-1', 'other']);
    });

    test('packets already in the fleet snapshot are not replayed', () async {
      final latest = packet(messageId: 'snap-1');
      when(source.fetchFleet).thenAnswer((_) async => [
            VesselRecord(
              vessel: const Vessel(
                deviceId: 'SHIP_001',
                name: 'KM Test',
                registrationNumber: '-',
                homePort: '-',
                ownerName: '-',
              ),
              latest: latest,
            ),
          ]);
      await repo.loadFleet();
      final received = <Telemetry>[];
      repo.telemetryUpdates.listen(received.add);
      gateway.emit(TelemetryReceived(latest));
      await Future<void>.delayed(Duration.zero);
      expect(received, isEmpty);
    });
  });

  group('EmergencyRepositoryImpl', () {
    test('validates locally before calling the backend', () async {
      final source = _MockEmergencySource();
      final repo = EmergencyRepositoryImpl(
        dataSource: source,
        gateway: FakeGateway(),
      );
      await expectLater(
        repo.performAction(emergency(), EmergencyActionType.resolved,
            operator: operatorUser, note: 'done'),
        throwsA(isA<EmergencyWorkflowException>()),
      );
      verifyNever(() => source.submitAction(any(), any(),
          operator: operatorUser,
          clientActionId: any(named: 'clientActionId'),
          note: any(named: 'note')));
    });

    test('sends an idempotency key with each action', () async {
      final source = _MockEmergencySource();
      final confirmed = emergency(status: EmergencyStatus.acknowledged);
      when(() => source.submitAction(any(), any(),
          operator: operatorUser,
          clientActionId: any(named: 'clientActionId'),
          note: any(named: 'note'))).thenAnswer((_) async => confirmed);
      final repo =
          EmergencyRepositoryImpl(dataSource: source, gateway: FakeGateway());
      final result = await repo.performAction(
          emergency(), EmergencyActionType.acknowledged,
          operator: operatorUser);
      expect(result.status, EmergencyStatus.acknowledged);
      final key = verify(() => source.submitAction(
          'EMG-1', EmergencyActionType.acknowledged,
          operator: operatorUser,
          clientActionId: captureAny(named: 'clientActionId'),
          note: any(named: 'note'))).captured.single as String;
      expect(key, startsWith('op-1-EMG-1-acknowledged-'));
    });
  });
}
