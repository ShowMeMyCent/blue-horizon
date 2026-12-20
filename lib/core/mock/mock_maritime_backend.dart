import 'dart:async';
import 'dart:math' as math;

import '../../features/emergency/domain/emergency_workflow.dart';
import '../../shared/models/emergency_event.dart';
import '../../shared/models/ground_station.dart';
import '../../shared/models/telemetry.dart';
import '../../shared/models/vessel.dart';
import '../../shared/models/vessel_status.dart';
import '../local_backend/local_maritime_backend.dart';
import '../realtime/realtime_gateway.dart';
import '../utils/geo.dart';
import 'mock_fleet.dart';

/// SIMULATION ONLY — feeds synthetic packets into the in-app backend.
///
/// Seeds seven days of synthetic history, then emits live packets on a short
/// demo interval (real transmitters report every 2 hours). It applies the
/// same emergency rules as the real backend so the UI workflow is exercised
/// end-to-end. Nothing here represents a real vessel or real position.
class MockMaritimeBackend extends LocalMaritimeBackend {
  MockMaritimeBackend({
    super.clock,
    int seed = 7,
    this.liveInterval = const Duration(seconds: 20),
    super.latency = const Duration(milliseconds: 350),
  }) : _random = math.Random(seed) {
    _seed();
  }

  final math.Random _random;
  final Duration liveInterval;

  Timer? _ticker;
  int _tick = 0;
  int _messageCounter = 0;

  @override
  Future<void> connect() async {
    if (linkState == RealtimeLinkState.connected) return;
    setLink(RealtimeLinkState.connecting);
    await Future<void>.delayed(latency);
    setLink(RealtimeLinkState.connected);
    _ticker ??= Timer.periodic(liveInterval, (_) => _onTick());
  }

  @override
  Future<void> disconnect() async {
    _ticker?.cancel();
    _ticker = null;
    setLink(RealtimeLinkState.disconnected);
  }

  @override
  Future<void> dispose() async {
    _ticker?.cancel();
    await super.dispose();
  }

  /// Simulates a crew pressing the SOS button. The packet is delivered
  /// twice (same message id) to mimic a Ground Station double-forward, which
  /// the app must deduplicate.
  void triggerSos(String deviceId) {
    final last = history[deviceId]?.lastOrNull;
    if (last == null) return;
    final packet = _packet(
      deviceId,
      _drift(last.position, 0.004),
      clock(),
      type: TelemetryMessageType.sos,
      lastBattery: last.batteryVoltage,
    );
    ingest(packet);
    Timer(const Duration(seconds: 3), () => emit(TelemetryReceived(packet)));
  }

  void _onTick() {
    _tick++;
    final now = clock();
    final live = MockFleet.vessels.where((v) => v.transmitsLive).toList();
    final profile = live[_random.nextInt(live.length)];
    final last = history[profile.deviceId]?.lastOrNull;
    final from = last?.position ?? profile.base;
    final hasOpen = openEmergencyFor(profile.deviceId) != null;
    ingest(_packet(
      profile.deviceId,
      _clampTo(profile.base, _drift(from, 0.01), 0.12),
      now,
      // A vessel in distress keeps retransmitting SOS.
      type: hasOpen ? TelemetryMessageType.sos : TelemetryMessageType.gps,
      lastBattery: last?.batteryVoltage,
    ));

    if (_tick.isEven) {
      for (final station in stations.values) {
        final updated = station.copyWith(
          online: true,
          lastSeenAt: now,
          packetsLastHour: 8 + _random.nextInt(10),
        );
        stations[station.id] = updated;
        emit(GroundStationChanged(updated));
      }
    }
  }

  void _seed() {
    final now = clock();
    for (final s in MockFleet.groundStations) {
      stations[s.id] = GroundStationStatus(
        id: s.id,
        name: s.name,
        online: true,
        location: s.location,
        lastSeenAt: now.subtract(Duration(seconds: 20 + _random.nextInt(60))),
        packetsLastHour: 8 + _random.nextInt(10),
      );
    }

    final seeded = <Telemetry>[];
    for (final p in MockFleet.vessels) {
      vessels[p.deviceId] = Vessel(
        deviceId: p.deviceId,
        name: p.name,
        registrationNumber: p.registrationNumber,
        homePort: p.homePort,
        ownerName: p.ownerName,
      );
      seeded.addAll(_seedVesselHistory(p, now));
    }

    // Past emergencies (resolved) and the currently active SOS.
    final ops = MockFleet.users[1];
    seeded
      ..addAll(_sosBurst(
          'SHIP_001', now.subtract(const Duration(days: 6, hours: 3))))
      ..addAll(_sosBurst(
          'SHIP_002', now.subtract(const Duration(days: 4, hours: 7))))
      ..addAll(_sosBurst(
          'SHIP_007', now.subtract(const Duration(days: 2, hours: 1))))
      ..addAll(_sosBurst(
        MockFleet.emergencyVesselId,
        now.subtract(const Duration(minutes: 25)),
      ));
    seeded.sort((a, b) => a.receivedAt.compareTo(b.receivedAt));

    const resolutions = {
      'SHIP_001': 'Engine failure. Towed back to Prigi by KM Sinar Jaya; '
          'crew safe.',
      'SHIP_002': 'Crew member injured. Picked up by Basarnas boat; '
          'vessel returned to port.',
      'SHIP_007': 'False alarm — button pressed accidentally, confirmed by '
          'radio contact with skipper.',
    };
    for (final packet in seeded) {
      ingest(packet, publish: false);
      final open = openEmergencyFor(packet.deviceId);
      final note = resolutions[packet.deviceId];
      // Replay the operator workflow once the burst's retransmission is in.
      if (open == null || note == null || open.packetCount != 2) continue;
      var e = open;
      final t0 = packet.receivedAt;
      e = EmergencyWorkflow.apply(e, EmergencyActionType.acknowledged,
          operator: ops, at: t0.add(const Duration(minutes: 3)));
      e = EmergencyWorkflow.apply(e, EmergencyActionType.handling,
          operator: ops,
          at: t0.add(const Duration(minutes: 11)),
          note: 'Coordinating with Basarnas and nearby vessels.');
      e = EmergencyWorkflow.apply(e, EmergencyActionType.resolved,
          operator: MockFleet.users[0],
          at: t0.add(Duration(minutes: 70 + _random.nextInt(90))),
          note: note);
      emergencies[e.id] = e;
    }
  }

  List<Telemetry> _seedVesselHistory(MockVesselProfile p, DateTime now) {
    final packets = <Telemetry>[];
    final oldest = now.subtract(const Duration(days: 7));
    final phase = _random.nextInt(36);
    var position = p.base;
    var t = now.subtract(p.lastReportAgo);
    for (var k = 0; t.isAfter(oldest); k++) {
      // ~7 % of scheduled reports are lost (never the most recent one).
      if (k == 0 || _random.nextDouble() > 0.07) {
        final cycle = ((k + phase) % 36) / 36;
        packets.add(_packet(
          p.deviceId,
          position,
          t,
          battery: 4.15 - 0.5 * (1 - cycle) + (_random.nextDouble() - .5) * .02,
        ));
      }
      position = _clampTo(p.base, _drift(position, 0.02), 0.12);
      final jitterSeconds = _random.nextInt(720) - 360;
      t = t.subtract(Duration(hours: 2, seconds: jitterSeconds));
    }
    return packets;
  }

  /// First SOS packet at [at] followed by a retransmission 4 minutes later.
  List<Telemetry> _sosBurst(String deviceId, DateTime at) {
    final base =
        MockFleet.vessels.firstWhere((v) => v.deviceId == deviceId).base;
    final p1 = _drift(base, 0.01);
    return [
      _packet(deviceId, p1, at, type: TelemetryMessageType.sos),
      _packet(deviceId, _drift(p1, 0.002), at.add(const Duration(minutes: 4)),
          type: TelemetryMessageType.sos),
    ];
  }

  Telemetry _packet(
    String deviceId,
    GeoPoint position,
    DateTime receivedAt, {
    TelemetryMessageType type = TelemetryMessageType.gps,
    double? battery,
    double? lastBattery,
  }) {
    final station = _nearestStation(position);
    final distance = Geo.distanceKm(position, station.location);
    final noise = _random.nextDouble() - 0.5;
    final rssi = (-68 - distance * 1.05 + noise * 8).round().clamp(-124, -60);
    final snr = (11 - distance * 0.28 + noise * 3).clamp(-12.0, 12.0);
    final voltage = battery ??
        ((lastBattery ?? 3.95) - 0.002 - _random.nextDouble() * 0.003)
            .clamp(3.55, 4.2);
    return Telemetry(
      messageId:
          'sim-$deviceId-${(++_messageCounter).toString().padLeft(6, '0')}',
      deviceId: deviceId,
      latitude: double.parse(position.latitude.toStringAsFixed(5)),
      longitude: double.parse(position.longitude.toStringAsFixed(5)),
      // GPS fix is taken a few seconds before the Ground Station receives it.
      timestamp: receivedAt.subtract(Duration(seconds: 2 + _random.nextInt(6))),
      receivedAt: receivedAt,
      reportedStatus: type == TelemetryMessageType.sos
          ? ReportedDeviceStatus.emergency
          : ReportedDeviceStatus.normal,
      messageType: type,
      batteryVoltage: double.parse(voltage.toStringAsFixed(2)),
      rssi: rssi,
      snr: double.parse(snr.toStringAsFixed(1)),
      groundStationId: station.id,
    );
  }

  GroundStationStatus _nearestStation(GeoPoint p) {
    final sorted = stations.values.toList()
      ..sort((a, b) => Geo.distanceKm(p, a.location)
          .compareTo(Geo.distanceKm(p, b.location)));
    return sorted.first;
  }

  GeoPoint _drift(GeoPoint from, double maxDeg) => GeoPoint(
        from.latitude + (_random.nextDouble() - 0.5) * maxDeg,
        from.longitude + (_random.nextDouble() - 0.5) * maxDeg,
      );

  /// Keeps simulated vessels within [maxDeg] of their fishing ground so they
  /// stay at sea.
  GeoPoint _clampTo(GeoPoint base, GeoPoint p, double maxDeg) => GeoPoint(
        p.latitude.clamp(base.latitude - maxDeg, base.latitude + maxDeg),
        p.longitude.clamp(base.longitude - maxDeg, base.longitude + maxDeg),
      );
}
