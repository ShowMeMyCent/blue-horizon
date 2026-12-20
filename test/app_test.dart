import 'dart:convert';

import 'package:blue_horizon/app.dart';
import 'package:blue_horizon/core/config/app_config.dart';
import 'package:blue_horizon/core/di/injector.dart';
import 'package:blue_horizon/core/map/map_config.dart';
import 'package:blue_horizon/core/mock/mock_fleet.dart';
import 'package:blue_horizon/core/mock/mock_maritime_backend.dart';
import 'package:blue_horizon/features/authentication/domain/auth_repository.dart';
import 'package:blue_horizon/shared/models/app_user.dart';
import 'package:blue_horizon/shared/repositories/fleet_monitor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _config = AppConfig(
  dataSourceMode: DataSourceMode.mock,
  apiBaseUrl: 'http://localhost',
  realtimeUri: null,
  mqttTopicRoot: 'bluehorizon',
  // Platform map views cannot render in widget tests.
  map: MapConfig(enabled: false),
  // Unreachable: weather requests fail fast and must not block the UI.
  openMeteoMarineUrl: 'http://127.0.0.1:9/marine',
  openMeteoForecastUrl: 'http://127.0.0.1:9/forecast',
  weatherCacheTtl: Duration(minutes: 30),
);

Future<void> _boot(WidgetTester tester, {AppUser? user, Size? size}) async {
  if (size != null) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }
  await sl.reset();
  SharedPreferences.setMockInitialValues({
    if (user != null)
      'bh.session': jsonEncode({
        'user': user.toJson(),
        'access_token': 'test-token',
      }),
  });
  await tester.runAsync(() async {
    await configureDependencies(
      _config,
      mockBackend: MockMaritimeBackend(
        latency: Duration.zero,
        // Keep live simulation out of the way of assertions.
        liveInterval: const Duration(days: 1),
      ),
    );
    await sl<AuthRepository>().restore();
  });
  await tester.pumpWidget(const BlueHorizonApp());
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _shutdown(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await sl<MockMaritimeBackend>().disconnect();
  await sl<FleetMonitor>().dispose();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('shows the sign-in screen with demo accounts when signed out',
      (tester) async {
    await _boot(tester, size: const Size(1280, 900));
    expect(find.text('Operator sign in'), findsOneWidget);
    expect(find.text('Simulation mode — demo accounts'), findsOneWidget);
    await _shutdown(tester);
  });

  testWidgets('desktop layout uses the sidebar and shows the active SOS',
      (tester) async {
    await _boot(tester, user: MockFleet.users[1], size: const Size(1400, 1000));
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('Overview'), findsWidgets);
    expect(find.text('Emergency Center'), findsWidgets);
    expect(find.text('SIMULATED DATA'), findsOneWidget);
    // Persistent emergency banner for the seeded active SOS.
    expect(find.textContaining('ACTIVE SOS · KM Mina Bahari'), findsOneWidget);
    await _shutdown(tester);
  });

  testWidgets('mobile layout uses bottom navigation', (tester) async {
    await _boot(tester, user: MockFleet.users[1], size: const Size(390, 844));
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    for (final label in ['Home', 'Map', 'Alerts', 'Profile']) {
      expect(find.text(label), findsWidgets);
    }
    await tester.tap(find.text('Alerts'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('Active emergencies (1)'), findsOneWidget);
    await _shutdown(tester);
  });

  testWidgets('operator acknowledges, handles and resolves an SOS',
      (tester) async {
    await _boot(tester, user: MockFleet.users[1], size: const Size(1400, 1100));

    // Open the active emergency from the banner.
    await tester.tap(find.textContaining('ACTIVE SOS · KM Mina Bahari'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Operator workflow'), findsOneWidget);

    final resolve = find.widgetWithText(OutlinedButton, 'Resolve emergency');
    expect(tester.widget<OutlinedButton>(resolve).onPressed, isNull,
        reason: 'cannot resolve before acknowledging');

    await tester.tap(find.text('Acknowledge alert'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('ACKNOWLEDGED'), findsWidgets);

    await tester.tap(find.text('Mark as being handled'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byType(TextField).last, 'Basarnas notified');
    await tester.tap(find.text('Confirm'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('BEING HANDLED'), findsWidgets);

    await tester.tap(find.text('Resolve emergency'));
    await tester.pump(const Duration(milliseconds: 100));
    // Summary is mandatory.
    await tester.tap(find.text('Confirm'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Please describe the outcome.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Crew towed to port');
    await tester.tap(find.text('Confirm'));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('RESOLVED'), findsWidgets);
    expect(find.textContaining('Resolved by Rina Wulandari'), findsOneWidget);
    // Audit trail entries carry the operator identity.
    expect(
        find.textContaining('Rina Wulandari (usr-ops-01)'), findsNWidgets(3));
    // Banner disappears once nothing is open.
    expect(find.textContaining('ACTIVE SOS'), findsNothing);
    await _shutdown(tester);
  });

  testWidgets('viewer role cannot act on emergencies', (tester) async {
    await _boot(tester, user: MockFleet.users[2], size: const Size(1400, 1100));
    await tester.tap(find.textContaining('ACTIVE SOS · KM Mina Bahari'));
    await tester.pump(const Duration(milliseconds: 100));
    final ack = find.widgetWithText(FilledButton, 'Acknowledge alert');
    expect(tester.widget<FilledButton>(ack).onPressed, isNull);
    expect(find.textContaining('Your role is view-only'), findsOneWidget);
    await _shutdown(tester);
  });
}
