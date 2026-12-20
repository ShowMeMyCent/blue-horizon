import 'package:equatable/equatable.dart';

import '../../../shared/models/emergency_event.dart';
import '../../../shared/models/telemetry.dart';

enum AnalyticsEventType {
  all,
  gps,
  sos;

  String get label => switch (this) {
        all => 'All packets',
        gps => 'GPS reports',
        sos => 'SOS packets',
      };

  bool matches(Telemetry t) => switch (this) {
        all => true,
        gps => !t.isSos,
        sos => t.isSos,
      };
}

class AnalyticsFilter extends Equatable {
  const AnalyticsFilter({
    required this.from,
    required this.to,
    this.deviceId,
    this.eventType = AnalyticsEventType.all,
  });

  /// `null` means the whole fleet.
  final String? deviceId;
  final DateTime from;
  final DateTime to;
  final AnalyticsEventType eventType;

  AnalyticsFilter copyWith({
    String? Function()? deviceId,
    DateTime? from,
    DateTime? to,
    AnalyticsEventType? eventType,
  }) =>
      AnalyticsFilter(
        deviceId: deviceId != null ? deviceId() : this.deviceId,
        from: from ?? this.from,
        to: to ?? this.to,
        eventType: eventType ?? this.eventType,
      );

  @override
  List<Object?> get props => [deviceId, from, to, eventType];
}

class DailyCounts extends Equatable {
  const DailyCounts(this.day, {this.gps = 0, this.sos = 0});

  final DateTime day;
  final int gps;
  final int sos;

  @override
  List<Object> get props => [day, gps, sos];
}

class DailyValue extends Equatable {
  const DailyValue(this.day, this.value);

  final DateTime day;
  final double value;

  @override
  List<Object> get props => [day, value];
}

class TimedValue extends Equatable {
  const TimedValue(this.time, this.value);

  final DateTime time;
  final double value;

  @override
  List<Object> get props => [time, value];
}

class IntervalBucket extends Equatable {
  const IntervalBucket(this.label, this.count, {this.withinSchedule = true});

  final String label;
  final int count;

  /// Whether intervals in this bucket are consistent with the schedule.
  final bool withinSchedule;

  @override
  List<Object> get props => [label, count, withinSchedule];
}

class AnalyticsReport extends Equatable {
  const AnalyticsReport({
    required this.activity,
    required this.emergenciesPerDay,
    required this.availability,
    required this.intervals,
    required this.battery,
    required this.rssi,
    required this.snr,
    required this.totalPackets,
    required this.totalEmergencies,
    required this.overallAvailability,
  });

  final List<DailyCounts> activity;
  final List<DailyValue> emergenciesPerDay;

  /// Received scheduled reports ÷ expected reports, 0–1, per day.
  final List<DailyValue> availability;
  final List<IntervalBucket> intervals;

  /// Single-vessel series; empty for fleet-wide reports.
  final List<TimedValue> battery;
  final List<TimedValue> rssi;
  final List<TimedValue> snr;

  final int totalPackets;
  final int totalEmergencies;
  final double? overallAvailability;

  @override
  List<Object?> get props => [
        activity,
        emergenciesPerDay,
        availability,
        intervals,
        battery,
        rssi,
        snr,
        totalPackets,
        totalEmergencies,
        overallAvailability,
      ];
}

/// Pure aggregation of telemetry and emergency records.
abstract final class AnalyticsCalculator {
  static DateTime _day(DateTime t) {
    final l = t.toLocal();
    return DateTime(l.year, l.month, l.day);
  }

  static List<DateTime> _days(DateTime from, DateTime to) {
    final days = <DateTime>[];
    var d = _day(from);
    final last = _day(to);
    while (!d.isAfter(last)) {
      days.add(d);
      d = DateTime(d.year, d.month, d.day + 1);
    }
    return days;
  }

  static AnalyticsReport build({
    required Map<String, List<Telemetry>> packetsByVessel,
    required List<EmergencyEvent> emergencies,
    required AnalyticsFilter filter,
    required Duration expectedInterval,
  }) {
    bool inRange(DateTime t) =>
        !t.isBefore(filter.from) && !t.isAfter(filter.to);

    final vessels = filter.deviceId == null
        ? packetsByVessel.keys.toList()
        : [filter.deviceId!];
    final packets = [
      for (final id in vessels)
        ...?packetsByVessel[id]?.where((t) => inRange(t.receivedAt)),
    ];
    final days = _days(filter.from, filter.to);

    // Activity per day, split by packet type.
    final gpsByDay = <DateTime, int>{};
    final sosByDay = <DateTime, int>{};
    for (final p in packets.where(filter.eventType.matches)) {
      final map = p.isSos ? sosByDay : gpsByDay;
      final d = _day(p.receivedAt);
      map[d] = (map[d] ?? 0) + 1;
    }
    final activity = [
      for (final d in days)
        DailyCounts(d, gps: gpsByDay[d] ?? 0, sos: sosByDay[d] ?? 0),
    ];

    // Emergency events per day (by first SOS reception).
    final relevantEmergencies = emergencies
        .where((e) =>
            inRange(e.receivedAt) &&
            (filter.deviceId == null || e.deviceId == filter.deviceId))
        .toList();
    final emergencyByDay = <DateTime, int>{};
    for (final e in relevantEmergencies) {
      final d = _day(e.receivedAt);
      emergencyByDay[d] = (emergencyByDay[d] ?? 0) + 1;
    }

    // Communication availability: scheduled reports received vs expected,
    // pro-rated for partially covered days.
    final scheduled = packets.where((p) => !p.isSos).toList();
    final receivedByDay = <DateTime, int>{};
    for (final p in scheduled) {
      final d = _day(p.receivedAt);
      receivedByDay[d] = (receivedByDay[d] ?? 0) + 1;
    }
    var totalExpected = 0.0;
    var totalReceived = 0;
    final availability = <DailyValue>[];
    for (final d in days) {
      final next = DateTime(d.year, d.month, d.day + 1);
      final start =
          d.isBefore(filter.from.toLocal()) ? filter.from.toLocal() : d;
      final end =
          next.isAfter(filter.to.toLocal()) ? filter.to.toLocal() : next;
      final covered = end.difference(start);
      if (covered <= Duration.zero) continue;
      final expected =
          covered.inSeconds / expectedInterval.inSeconds * vessels.length;
      final received = receivedByDay[d] ?? 0;
      totalExpected += expected;
      totalReceived += received;
      if (expected >= 0.5) {
        availability.add(DailyValue(d, (received / expected).clamp(0.0, 1.0)));
      }
    }

    // Reporting intervals between consecutive scheduled reports per vessel.
    final intervalMinutes = <int>[];
    for (final id in vessels) {
      final list = scheduled.where((p) => p.deviceId == id).toList()
        ..sort((a, b) => a.receivedAt.compareTo(b.receivedAt));
      for (var i = 1; i < list.length; i++) {
        intervalMinutes.add(
            list[i].receivedAt.difference(list[i - 1].receivedAt).inMinutes);
      }
    }
    final expectedMin = expectedInterval.inMinutes;
    int count(bool Function(int m) test) => intervalMinutes.where(test).length;
    final intervals = [
      IntervalBucket(
        '< ${_h(expectedMin * 0.9)}',
        count((m) => m < expectedMin * 0.9),
      ),
      IntervalBucket(
        '≈ ${_h(expectedMin.toDouble())}',
        count((m) => m >= expectedMin * 0.9 && m <= expectedMin * 1.1),
      ),
      IntervalBucket(
        '${_h(expectedMin * 1.1)}–${_h(expectedMin * 2.0)}',
        count((m) => m > expectedMin * 1.1 && m <= expectedMin * 2),
        withinSchedule: false,
      ),
      IntervalBucket(
        '> ${_h(expectedMin * 2.0)}',
        count((m) => m > expectedMin * 2),
        withinSchedule: false,
      ),
    ];

    final single = filter.deviceId != null;
    final ordered = [...packets]
      ..sort((a, b) => a.receivedAt.compareTo(b.receivedAt));
    List<TimedValue> series(num? Function(Telemetry t) pick) => !single
        ? const []
        : [
            for (final p in ordered)
              if (pick(p) != null)
                TimedValue(p.receivedAt, pick(p)!.toDouble()),
          ];

    return AnalyticsReport(
      activity: activity,
      emergenciesPerDay: [
        for (final d in days)
          DailyValue(d, (emergencyByDay[d] ?? 0).toDouble()),
      ],
      availability: availability,
      intervals: intervals,
      battery: series((t) => t.batteryVoltage),
      rssi: series((t) => t.rssi),
      snr: series((t) => t.snr),
      totalPackets: packets.where(filter.eventType.matches).length,
      totalEmergencies: relevantEmergencies.length,
      overallAvailability: totalExpected < 0.5
          ? null
          : (totalReceived / totalExpected).clamp(0.0, 1.0),
    );
  }

  static String _h(double minutes) {
    final h = minutes / 60;
    return h == h.roundToDouble()
        ? '${h.round()} h'
        : '${h.toStringAsFixed(1)} h';
  }
}
