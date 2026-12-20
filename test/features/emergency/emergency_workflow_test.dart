import 'package:blue_horizon/features/emergency/domain/emergency_packet_processor.dart';
import 'package:blue_horizon/features/emergency/domain/emergency_workflow.dart';
import 'package:blue_horizon/shared/models/emergency_event.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fixtures.dart';

void main() {
  group('EmergencyWorkflow', () {
    final later = t0.add(const Duration(minutes: 3));

    test('records acknowledgement with operator identity and time', () {
      final e = EmergencyWorkflow.apply(
        emergency(),
        EmergencyActionType.acknowledged,
        operator: operatorUser,
        at: later,
      );
      expect(e.status, EmergencyStatus.acknowledged);
      expect(e.updatedAt, later);
      final a = e.actions.last;
      expect(a.type, EmergencyActionType.acknowledged);
      expect(a.operatorId, operatorUser.id);
      expect(a.operatorName, operatorUser.name);
      expect(a.timestamp, later);
    });

    test('follows Acknowledge → Handling → Resolve', () {
      var e = emergency();
      e = EmergencyWorkflow.apply(e, EmergencyActionType.acknowledged,
          operator: operatorUser, at: later);
      e = EmergencyWorkflow.apply(e, EmergencyActionType.handling,
          operator: operatorUser, at: later);
      e = EmergencyWorkflow.apply(e, EmergencyActionType.resolved,
          operator: operatorUser, at: later, note: 'Crew rescued');
      expect(e.status, EmergencyStatus.resolved);
      expect(e.actions.last.note, 'Crew rescued');
      expect(EmergencyWorkflow.allowedActions(e.status), isEmpty);
    });

    test('cannot resolve or handle before acknowledging', () {
      for (final action in [
        EmergencyActionType.handling,
        EmergencyActionType.resolved,
      ]) {
        expect(
          () => EmergencyWorkflow.apply(emergency(), action,
              operator: operatorUser, at: later, note: 'x'),
          throwsA(isA<EmergencyWorkflowException>()),
        );
      }
    });

    test('resolving requires a summary', () {
      final acked = emergency(status: EmergencyStatus.acknowledged);
      expect(
        () => EmergencyWorkflow.apply(acked, EmergencyActionType.resolved,
            operator: operatorUser, at: later, note: '  '),
        throwsA(isA<EmergencyWorkflowException>()),
      );
    });

    test('viewers are not authorised to act', () {
      expect(
        () => EmergencyWorkflow.apply(
            emergency(), EmergencyActionType.acknowledged,
            operator: viewerUser, at: later),
        throwsA(isA<EmergencyWorkflowException>()),
      );
    });
  });

  group('EmergencyPacketProcessor', () {
    const processor = EmergencyPacketProcessor();
    String newId() => 'EMG-NEW';

    test('an SOS with no open event creates an ACTIVE emergency', () {
      final e = processor.process(packet(sos: true),
          openEvent: null, vesselName: 'KM Test', newId: newId);
      expect(e, isNotNull);
      expect(e!.status, EmergencyStatus.active);
      expect(e.id, 'EMG-NEW');
      expect(e.actions.single.type, EmergencyActionType.sosReceived);
    });

    test('normal GPS with no open event is ignored', () {
      expect(
        processor.process(packet(),
            openEvent: null, vesselName: 'KM Test', newId: newId),
        isNull,
      );
    });

    test('normal GPS updates position but never clears the emergency', () {
      final open = emergency(status: EmergencyStatus.acknowledged);
      final later = t0.add(const Duration(hours: 2));
      final e = processor.process(
        packet(at: later, lat: -8.6, lon: 111.9),
        openEvent: open,
        vesselName: 'KM Test',
        newId: newId,
      )!;
      expect(e.status, EmergencyStatus.acknowledged);
      expect(e.isOpen, isTrue);
      expect(e.lastKnownPosition.latitude, -8.6);
      expect(e.lastPacketAt, later);
      expect(e.packetCount, open.packetCount);
    });

    test('repeated SOS increments the packet count', () {
      final e = processor.process(packet(sos: true),
          openEvent: emergency(), vesselName: 'KM Test', newId: newId)!;
      expect(e.packetCount, 2);
      expect(e.actions.last.type, EmergencyActionType.sosRepeated);
    });
  });
}
