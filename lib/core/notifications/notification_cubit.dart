import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'notification_service.dart';

class NotificationState extends Equatable {
  const NotificationState({
    this.items = const [],
    this.unread = 0,
    this.latest,
  });

  /// Newest first.
  final List<AppNotification> items;
  final int unread;

  /// Most recently delivered notification, used to trigger pop-ups.
  final AppNotification? latest;

  @override
  List<Object?> get props => [items, unread, latest];
}

/// Notification centre: keeps the list and unread count.
class NotificationCubit extends Cubit<NotificationState> {
  NotificationCubit(NotificationService service)
      : super(const NotificationState()) {
    _subscription = service.notifications.listen(_onNotification);
  }

  late final StreamSubscription<AppNotification> _subscription;

  void _onNotification(AppNotification n) {
    if (state.items.any((i) => i.id == n.id)) return;
    emit(NotificationState(
      items: [n, ...state.items].take(50).toList(),
      unread: state.unread + 1,
      latest: n,
    ));
  }

  void markAllRead() => emit(NotificationState(items: state.items));

  @override
  Future<void> close() async {
    await _subscription.cancel();
    return super.close();
  }
}
