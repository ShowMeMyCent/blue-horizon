import 'package:equatable/equatable.dart';

import '../../../core/constants/app_constants.dart';
import '../../../shared/models/telemetry.dart';
import '../../../shared/models/vessel_status.dart';

/// Operator-configurable timing rules that separate "awaiting the next
/// scheduled report" from "stale" and "presumed communication failure".
class StatusThresholds extends Equatable {
  const StatusThresholds({
    this.expectedInterval = AppConstants.defaultReportInterval,
    this.staleAfter = AppConstants.defaultStaleAfter,
    this.offlineAfter = AppConstants.defaultOfflineAfter,
  });

  /// Normal idle reporting interval of the transmitter.
  final Duration expectedInterval;

  /// Silence after which the last position is flagged as outdated. Must be
  /// at least [expectedInterval] so a vessel is never flagged just for being
  /// between scheduled reports.
  final Duration staleAfter;

  /// Silence after which communication failure is presumed.
  final Duration offlineAfter;

  /// Returns a human-readable problem, or `null` when consistent.
  String? validate() {
    if (expectedInterval <= Duration.zero) {
      return 'Reporting interval must be positive.';
    }
    if (staleAfter < expectedInterval) {
      return 'Stale threshold must not be shorter than the reporting interval.';
    }
    if (offlineAfter <= staleAfter) {
      return 'Offline threshold must be longer than the stale threshold.';
    }
    return null;
  }

  @override
  List<Object> get props => [expectedInterval, staleAfter, offlineAfter];
}

class VesselStatusPolicy {
  const VesselStatusPolicy(this.thresholds);

  final StatusThresholds thresholds;

  /// An open emergency always wins: the status stays EMERGENCY until an
  /// operator resolves it, regardless of later normal telemetry.
  VesselStatus evaluate({
    required Telemetry? latest,
    required bool hasOpenEmergency,
    required DateTime now,
  }) {
    if (hasOpenEmergency) return VesselStatus.emergency;
    if (latest == null) return VesselStatus.offline;
    final silence = now.difference(latest.receivedAt);
    if (silence > thresholds.offlineAfter) return VesselStatus.offline;
    if (silence > thresholds.staleAfter) return VesselStatus.stale;
    return VesselStatus.normal;
  }

  DateTime? nextReportDue(Telemetry? latest) =>
      latest?.receivedAt.add(thresholds.expectedInterval);
}
