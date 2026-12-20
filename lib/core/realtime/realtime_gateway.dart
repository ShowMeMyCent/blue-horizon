import '../../shared/models/emergency_event.dart';
import '../../shared/models/ground_station.dart';
import '../../shared/models/telemetry.dart';

/// Events pushed by the backend's realtime event service.
sealed class RealtimeEvent {
  const RealtimeEvent();
}

class TelemetryReceived extends RealtimeEvent {
  const TelemetryReceived(this.telemetry);
  final Telemetry telemetry;
}

/// Emergency record created or changed by the backend (new SOS, packet
/// received, operator action by anyone).
class EmergencyChanged extends RealtimeEvent {
  const EmergencyChanged(this.event);
  final EmergencyEvent event;
}

class GroundStationChanged extends RealtimeEvent {
  const GroundStationChanged(this.status);
  final GroundStationStatus status;
}

enum RealtimeLinkState {
  disconnected,
  connecting,
  connected,
  reconnecting,
  failed;

  String get label => switch (this) {
        disconnected => 'Disconnected',
        connecting => 'Connecting',
        connected => 'Connected',
        reconnecting => 'Reconnecting',
        failed => 'Connection failed',
      };
}

/// Transport-agnostic realtime channel. Implementations: MQTT (backend event
/// broker) and the in-process simulator.
abstract class RealtimeGateway {
  Stream<RealtimeEvent> get events;
  Stream<RealtimeLinkState> get linkStates;
  RealtimeLinkState get linkState;

  /// Connects and (re)subscribes. Safe to call repeatedly.
  Future<void> connect();
  Future<void> disconnect();
}
