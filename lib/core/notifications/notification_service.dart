import 'dart:async';

import 'package:equatable/equatable.dart';

import '../../shared/models/emergency_event.dart';

enum NotificationSeverity { info, emergency }

class AppNotification extends Equatable {
  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.timestamp,
    required this.severity,
    this.emergencyId,
  });

  final String id;
  final String title;
  final String body;
  final DateTime timestamp;
  final NotificationSeverity severity;
  final String? emergencyId;

  @override
  List<Object?> get props =>
      [id, title, body, timestamp, severity, emergencyId];
}

/// Delivery channel for operator notifications.
///
/// [InAppNotificationService] drives the notification centre and the
/// emergency pop-up. A push implementation (e.g. Firebase Cloud Messaging)
/// can be added behind this interface; push delivery must be triggered by
/// the backend so alerts arrive even when the app is closed.
abstract class NotificationService {
  Stream<AppNotification> get notifications;
  void notifyEmergency(EmergencyEvent event);
  void notify(AppNotification notification);
}

class InAppNotificationService implements NotificationService {
  final _controller = StreamController<AppNotification>.broadcast();

  @override
  Stream<AppNotification> get notifications => _controller.stream;

  @override
  void notifyEmergency(EmergencyEvent event) => notify(
        AppNotification(
          id: 'sos-${event.id}',
          title: 'SOS — ${event.vesselName}',
          body: '${event.deviceId} sent an emergency signal.',
          timestamp: event.receivedAt,
          severity: NotificationSeverity.emergency,
          emergencyId: event.id,
        ),
      );

  @override
  void notify(AppNotification notification) {
    if (!_controller.isClosed) _controller.add(notification);
  }

  Future<void> dispose() => _controller.close();
}
