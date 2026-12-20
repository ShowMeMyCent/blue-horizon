part of 'vessel_bloc.dart';

sealed class VesselEvent {
  const VesselEvent();
}

/// Loads the fleet and starts live updates. Also used to retry.
class VesselMonitoringStarted extends VesselEvent {
  const VesselMonitoringStarted();
}

class VesselSelected extends VesselEvent {
  const VesselSelected(this.deviceId);

  /// `null` clears the selection.
  final String? deviceId;
}

class VesselSearchChanged extends VesselEvent {
  const VesselSearchChanged(this.query);
  final String query;
}

class VesselStatusFilterChanged extends VesselEvent {
  const VesselStatusFilterChanged(this.status);

  /// `null` shows all statuses.
  final VesselStatus? status;
}

class _FleetSnapshotReceived extends VesselEvent {
  const _FleetSnapshotReceived(this.snapshot);
  final FleetSnapshot snapshot;
}
