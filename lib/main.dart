import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app.dart';
import 'core/config/app_config.dart';
import 'core/di/injector.dart';
import 'features/authentication/domain/auth_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting();
  await configureDependencies(AppConfig.fromEnvironment());
  sl.registerSingleton<Connectivity>(Connectivity());
  await sl<AuthRepository>().restore();
  runApp(const BlueHorizonApp());
}
