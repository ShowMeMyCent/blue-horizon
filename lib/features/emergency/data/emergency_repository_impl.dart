import 'dart:async';
import 'dart:math' as math;

import '../../../core/realtime/realtime_gateway.dart';
import '../../../core/utils/message_deduplicator.dart';
import '../../../shared/models/app_user.dart';
import '../../../shared/models/emergency_event.dart';
import '../domain/emergency_repository.dart';
import '../domain/emergency_workflow.dart';
import 'emergency_data_source.dart';

class EmergencyRepositoryImpl implements EmergencyRepository {
  EmergencyRepositoryImpl({
    required EmergencyDataSource dataSource,
    required RealtimeGateway gateway,
  }) : _dataSource = dataSource {
    _subscription = gateway.events.listen((event) {
      if (event is! EmergencyChanged) return;
      final e = event.event;
      // QoS 1 may redeliver; a record version is identified by its update
      // time.
      if (_dedup.register('${e.id}@${e.updatedAt.toIso8601String()}')) {
        _updates.add(e);
      }
    });
  }

  final EmergencyDataSource _dataSource;
  final _dedup = MessageDeduplicator(capacity: 500);
  final _updates = StreamController<EmergencyEvent>.broadcast();
  final _random = math.Random();
  late final StreamSubscription<RealtimeEvent> _subscription;

  @override
  Stream<EmergencyEvent> get updates => _updates.stream;

  @override
  Future<List<EmergencyEvent>> fetchEmergencies({DateTime? since}) =>
      _dataSource.fetchEmergencies(since: since);

  @override
  Future<EmergencyEvent> performAction(
    EmergencyEvent event,
    EmergencyActionType action, {
    required AppUser operator,
    String? note,
  }) async {
    EmergencyWorkflow.validate(event, action, operator, note: note);
    final clientActionId = '${operator.id}-${event.id}-${action.name}-'
        '${_random.nextInt(0x7fffffff).toRadixString(16)}';
    final confirmed = await _dataSource.submitAction(
      event.id,
      action,
      operator: operator,
      clientActionId: clientActionId,
      note: note,
    );
    _dedup.register('${confirmed.id}@${confirmed.updatedAt.toIso8601String()}');
    return confirmed;
  }

  Future<void> dispose() async {
    await _subscription.cancel();
    await _updates.close();
  }
}
