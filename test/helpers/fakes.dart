import 'dart:async';

import 'package:blue_horizon/core/realtime/realtime_gateway.dart';
import 'package:blue_horizon/features/settings/domain/app_settings.dart';

class FakeGateway implements RealtimeGateway {
  final _events = StreamController<RealtimeEvent>.broadcast(sync: true);
  final _links = StreamController<RealtimeLinkState>.broadcast(sync: true);

  void emit(RealtimeEvent e) => _events.add(e);
  void link(RealtimeLinkState s) => _links.add(s);

  @override
  Stream<RealtimeEvent> get events => _events.stream;

  @override
  Stream<RealtimeLinkState> get linkStates => _links.stream;

  @override
  RealtimeLinkState get linkState => RealtimeLinkState.connected;

  @override
  Future<void> connect() async {}

  @override
  Future<void> disconnect() async {}
}

class FakeSettingsRepository implements SettingsRepository {
  FakeSettingsRepository([this._current = const AppSettings()]);

  AppSettings _current;
  final _changes = StreamController<AppSettings>.broadcast();

  @override
  AppSettings get current => _current;

  @override
  Stream<AppSettings> get changes => _changes.stream;

  @override
  Future<void> load() async {}

  @override
  Future<void> save(AppSettings settings) async {
    _current = settings;
    _changes.add(settings);
  }
}
