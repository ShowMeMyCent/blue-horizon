import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'core/constants/app_constants.dart';
import 'core/di/injector.dart';
import 'core/routing/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/authentication/domain/auth_repository.dart';
import 'features/authentication/presentation/bloc/auth_bloc.dart';

class BlueHorizonApp extends StatefulWidget {
  const BlueHorizonApp({super.key});

  @override
  State<BlueHorizonApp> createState() => _BlueHorizonAppState();
}

class _BlueHorizonAppState extends State<BlueHorizonApp> {
  late final AuthBloc _auth = AuthBloc(sl<AuthRepository>());
  late final GoRouter _router = createRouter(_auth);

  @override
  void dispose() {
    _router.dispose();
    _auth.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _auth,
      child: MaterialApp.router(
        title: AppConstants.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        routerConfig: _router,
      ),
    );
  }
}
