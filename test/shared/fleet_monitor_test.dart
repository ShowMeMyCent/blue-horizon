import 'dart:async';

import 'package:blue_horizon/features/emergency/domain/emergency_repository.dart';
import 'package:blue_horizon/features/vessel_monitoring/domain/vessel_repository.dart';
import 'package:blue_horizon/shared/models/emergency_event.dart';
import 'package:blue_horizon/shared/models/telemetry.dart';
import 'package:blue_horizon/shared/models/vessel.dart';
import 'package:blue_horizon/shared/models/vessel_status.dart';
import 'package:blue_horizon/shared/repositories/fleet_monitor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/fakes.dart';
import '../helpers/fixtures.dart';

class _MockVessels extends Mock implements VesselRepository {}

class _MockEmergencies extends Mock implements EmergencyRepository {}

const _vessel = Vessel(
  deviceId: 'SHIP_001',
  name: 'KM Test',
  registrationNumber: '-',
  homePort: '-',
  ownerName: '-',
);

void main() {
  late _MockVessels vessels;
  late _MockEmergencies emergencies;
  late StreamController<Telemetry> telemetry;
  late StreamController<EmergencyEvent> emergencyUpdates;
  late DateTime now;
  late FleetMonitor monitor;

  setUp(() {
    vessels = _MockVessels();
    emergencies = _MockEmergencies();
    telemetry = StreamController.broadcast(sync: true);
    emergencyUpdates = StreamController.broadcast(sync: true);
    now = t0;
    when(() => vessels.telemetryUpdates).thenAnswer((_) => telemetry.stream);
    when(() => emergencies.updates).thenAnswer((_) => emergencyUpdates.stream);
    when(vessels.loadFleet).thenAnswer(
        (_) async => [VesselRecord(vessel: _vessel, latest: packet(at: t0))]);
    when(() => emergencies.fetchEmergencies(since: any(named: 'since')))
        .thenAnswer((_) async => []);
    monitor = FleetMonitor(
      vessels: vessels,
      emergencies: emergencies,
      settings: FakeSettingsRepository(),
      gateway: FakeGateway(),
      clock: () => now,
      evaluationPeriod: const Duration(hours: 1),
    );
  });

  tearDown(() => monitor.dispose());

  VesselStatus status() => monitor.current!.vessels['SHIP_001']!.status;

  test('SOS keeps the vessel in EMERGENCY until an operator resolves it',
      () async {
    await monitor.start();
    expect(status(), VesselStatus.normal);

    final sos = emergency();
    emergencyUpdates.add(sos);
    expect(status(), VesselStatus.emergency);

    // Normal GPS afterwards must not clear the emergency.
    now = t0.add(const Duration(hours: 2));
    telemetry.add(packet(at: now));
    expect(status(), VesselStatus.emergency);

    emergencyUpdates.add(sos.copyWith(
      status: EmergencyStatus.resolved,
      updatedAt: now,
    ));
    expect(status(), VesselStatus.normal);
  });

  test('re-evaluates time-based status on refresh', () async {
    await monitor.start();
    now = t0.add(const Duration(hours: 4));
    await monitor.refresh();
    expect(status(), VesselStatus.stale);
    now = t0.add(const Duration(hours: 7));
    await monitor.refresh();
    expect(status(), VesselStatus.offline);
  });

  test('unchanged vessels keep their instance (no needless rebuilds)',
      () async {
    await monitor.start();
    final before = monitor.current!.vessels['SHIP_001'];
    telemetry.add(packet(deviceId: 'SHIP_999', at: t0));
    final after = monitor.current!.vessels['SHIP_001'];
    expect(identical(before, after), isTrue);
    expect(monitor.current!.vessels, contains('SHIP_999'));
  });
}
