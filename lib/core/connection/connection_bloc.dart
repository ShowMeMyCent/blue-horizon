import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../shared/models/ground_station.dart';
import '../../shared/repositories/system_status_repository.dart';
import '../realtime/realtime_gateway.dart';

enum InternetStatus { unknown, online, offline }

enum SystemHealth { healthy, degraded, down }

sealed class ConnectionEvent {
  const ConnectionEvent();
}

class ConnectionMonitoringStarted extends ConnectionEvent {
  const ConnectionMonitoringStarted();
}

class ConnectionReconnectRequested extends ConnectionEvent {
  const ConnectionReconnectRequested();
}

class _LinkChanged extends ConnectionEvent {
  const _LinkChanged(this.state);
  final RealtimeLinkState state;
}

class _InternetChanged extends ConnectionEvent {
  const _InternetChanged(this.status);
  final InternetStatus status;
}

class _GroundStationChanged extends ConnectionEvent {
  const _GroundStationChanged(this.station);
  final GroundStationStatus station;
}

class _GroundStationsLoaded extends ConnectionEvent {
  const _GroundStationsLoaded(this.stations);
  final List<GroundStationStatus> stations;
}

class SystemConnectionState extends Equatable {
  const SystemConnectionState({
    this.link = RealtimeLinkState.disconnected,
    this.internet = InternetStatus.unknown,
    this.groundStations = const [],
  });

  final RealtimeLinkState link;
  final InternetStatus internet;
  final List<GroundStationStatus> groundStations;

  int get onlineStations => groundStations.where((s) => s.online).length;

  SystemHealth get health {
    if (internet == InternetStatus.offline ||
        link == RealtimeLinkState.failed ||
        link == RealtimeLinkState.disconnected) {
      return SystemHealth.down;
    }
    if (link != RealtimeLinkState.connected ||
        (groundStations.isNotEmpty && onlineStations < groundStations.length)) {
      return SystemHealth.degraded;
    }
    return SystemHealth.healthy;
  }

  SystemConnectionState copyWith({
    RealtimeLinkState? link,
    InternetStatus? internet,
    List<GroundStationStatus>? groundStations,
  }) =>
      SystemConnectionState(
        link: link ?? this.link,
        internet: internet ?? this.internet,
        groundStations: groundStations ?? this.groundStations,
      );

  @override
  List<Object> get props => [link, internet, groundStations];
}

/// Backend realtime link, device internet connectivity and Ground Station
/// availability.
class ConnectionBloc extends Bloc<ConnectionEvent, SystemConnectionState> {
  ConnectionBloc({
    required SystemStatusRepository repository,
    Connectivity? connectivity,
  })  : _repository = repository,
        _connectivity = connectivity,
        super(SystemConnectionState(link: repository.linkState)) {
    on<ConnectionMonitoringStarted>(_onStarted);
    on<ConnectionReconnectRequested>(_onReconnect);
    on<_LinkChanged>((e, emit) => emit(state.copyWith(link: e.state)));
    on<_InternetChanged>(_onInternet);
    on<_GroundStationsLoaded>(
        (e, emit) => emit(state.copyWith(groundStations: e.stations)));
    on<_GroundStationChanged>(_onStation);
  }

  final SystemStatusRepository _repository;
  final Connectivity? _connectivity;
  final _subscriptions = <StreamSubscription<Object?>>[];

  Future<void> _onStarted(
    ConnectionMonitoringStarted event,
    Emitter<SystemConnectionState> emit,
  ) async {
    _subscriptions
      ..add(_repository.linkStates.listen((s) => add(_LinkChanged(s))))
      ..add(_repository.groundStationUpdates
          .listen((s) => add(_GroundStationChanged(s))));
    final connectivity = _connectivity;
    if (connectivity != null) {
      _subscriptions.add(connectivity.onConnectivityChanged.listen(
        (r) => add(_InternetChanged(_map(r))),
        onError: (Object _) {},
      ));
      try {
        add(_InternetChanged(_map(await connectivity.checkConnectivity())));
      } on Object {
        // Connectivity is advisory; the realtime link state is authoritative.
      }
    }
    unawaited(_repository.connect());
    try {
      add(_GroundStationsLoaded(await _repository.fetchGroundStations()));
    } on Object {
      // Shown as "no data" in the UI; retried on reconnect.
    }
  }

  Future<void> _onReconnect(
    ConnectionReconnectRequested event,
    Emitter<SystemConnectionState> emit,
  ) async {
    await _repository.reconnect();
    try {
      add(_GroundStationsLoaded(await _repository.fetchGroundStations()));
    } on Object {
      // Keep the last known list.
    }
  }

  void _onInternet(_InternetChanged e, Emitter<SystemConnectionState> emit) {
    final wasOffline = state.internet == InternetStatus.offline;
    emit(state.copyWith(internet: e.status));
    if (wasOffline && e.status == InternetStatus.online) {
      add(const ConnectionReconnectRequested());
    }
  }

  void _onStation(
      _GroundStationChanged e, Emitter<SystemConnectionState> emit) {
    final list = [...state.groundStations];
    final i = list.indexWhere((s) => s.id == e.station.id);
    if (i == -1) {
      list.add(e.station);
    } else {
      list[i] = e.station;
    }
    emit(state.copyWith(groundStations: list));
  }

  static InternetStatus _map(List<ConnectivityResult> results) =>
      results.every((r) => r == ConnectivityResult.none)
          ? InternetStatus.offline
          : InternetStatus.online;

  @override
  Future<void> close() async {
    for (final s in _subscriptions) {
      await s.cancel();
    }
    return super.close();
  }
}
