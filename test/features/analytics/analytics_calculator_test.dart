import 'package:blue_horizon/features/analytics/domain/analytics_report.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fixtures.dart';

void main() {
  test('computes availability, intervals and per-type counts', () {
    // One vessel, 12 hours, reports every 2 h but one missing (at +6 h),
    // plus one SOS packet.
    final from = t0;
    final to = t0.add(const Duration(hours: 12));
    final packets = [
      for (final h in [0, 2, 4, 8, 10]) packet(at: t0.add(Duration(hours: h))),
      packet(at: t0.add(const Duration(hours: 9)), sos: true),
    ];

    final r = AnalyticsCalculator.build(
      packetsByVessel: {'SHIP_001': packets},
      emergencies: [emergency()],
      filter: AnalyticsFilter(from: from, to: to, deviceId: 'SHIP_001'),
      expectedInterval: const Duration(hours: 2),
    );

    expect(r.totalPackets, 6);
    expect(r.totalEmergencies, 1);
    // 5 scheduled reports received of 6 expected.
    expect(r.overallAvailability, closeTo(5 / 6, 0.001));
    // Intervals: 2,2,4,2 h → three on schedule, one in the 2.2–4 h bucket.
    expect(r.intervals.map((b) => b.count), [0, 3, 1, 0]);
    expect(r.battery, hasLength(6));
  });

  test('event-type filter and fleet-wide reports omit per-vessel series', () {
    final r = AnalyticsCalculator.build(
      packetsByVessel: {
        'A': [packet(deviceId: 'A'), packet(deviceId: 'A', sos: true)],
        'B': [packet(deviceId: 'B')],
      },
      emergencies: const [],
      filter: AnalyticsFilter(
        from: t0.subtract(const Duration(hours: 1)),
        to: t0.add(const Duration(hours: 1)),
        eventType: AnalyticsEventType.sos,
      ),
      expectedInterval: const Duration(hours: 2),
    );
    expect(r.totalPackets, 1);
    expect(r.battery, isEmpty);
    expect(r.rssi, isEmpty);
  });
}
