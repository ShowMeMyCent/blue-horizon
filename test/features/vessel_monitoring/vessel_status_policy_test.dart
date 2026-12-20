import 'package:blue_horizon/features/vessel_monitoring/domain/vessel_status_policy.dart';
import 'package:blue_horizon/shared/models/vessel_status.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fixtures.dart';

void main() {
  const policy = VesselStatusPolicy(StatusThresholds());
  final latest = packet(at: t0);

  VesselStatus at(Duration silence, {bool emergency = false}) =>
      policy.evaluate(
        latest: latest,
        hasOpenEmergency: emergency,
        now: t0.add(silence),
      );

  group('VesselStatusPolicy', () {
    test('is NORMAL while waiting for the next 2-hourly report', () {
      expect(at(const Duration(minutes: 5)), VesselStatus.normal);
      expect(at(const Duration(hours: 2)), VesselStatus.normal);
    });

    test('does not mark a vessel offline just because 2 h passed', () {
      expect(at(const Duration(hours: 2, minutes: 10)), VesselStatus.normal);
      expect(at(const Duration(hours: 3)), VesselStatus.stale);
    });

    test('distinguishes STALE from presumed communication failure', () {
      expect(at(const Duration(hours: 5, minutes: 59)), VesselStatus.stale);
      expect(at(const Duration(hours: 6, minutes: 1)), VesselStatus.offline);
    });

    test('a vessel that never reported is OFFLINE', () {
      expect(
        policy.evaluate(latest: null, hasOpenEmergency: false, now: t0),
        VesselStatus.offline,
      );
    });

    test('an open emergency overrides every time-based status', () {
      expect(at(Duration.zero, emergency: true), VesselStatus.emergency);
      expect(
          at(const Duration(days: 2), emergency: true), VesselStatus.emergency);
    });

    test('next report is due one interval after the last packet', () {
      expect(policy.nextReportDue(latest), t0.add(const Duration(hours: 2)));
    });
  });

  group('StatusThresholds.validate', () {
    test('accepts the defaults', () {
      expect(const StatusThresholds().validate(), isNull);
    });

    test('rejects a stale threshold shorter than the report interval', () {
      const t = StatusThresholds(
        expectedInterval: Duration(hours: 2),
        staleAfter: Duration(hours: 1),
        offlineAfter: Duration(hours: 6),
      );
      expect(t.validate(), isNotNull);
    });

    test('rejects offline not longer than stale', () {
      const t = StatusThresholds(
        staleAfter: Duration(hours: 3),
        offlineAfter: Duration(hours: 3),
      );
      expect(t.validate(), isNotNull);
    });
  });
}
