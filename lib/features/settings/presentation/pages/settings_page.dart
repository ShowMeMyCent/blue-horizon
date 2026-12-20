import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/di/injector.dart';
import '../../../../core/layout/breakpoints.dart';
import '../../../../core/map/map_config.dart';
import '../../../../core/routing/routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_logo.dart';
import '../../../../core/widgets/key_value_row.dart';
import '../../../../core/widgets/page_body.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../../shared/models/app_user.dart';
import '../../../authentication/presentation/bloc/auth_bloc.dart';
import '../../../marine_weather/domain/marine_conditions.dart';
import '../../../vessel_monitoring/domain/vessel_status_policy.dart';
import '../bloc/settings_cubit.dart';

/// Web: Settings. Mobile: Profile.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.select<AuthBloc, AppUser?>((b) => b.state.user);
    final mobile = context.isMobile;
    return BlocListener<SettingsCubit, SettingsState>(
      // Confirm explicit threshold saves; other settings apply instantly.
      listenWhen: (a, b) =>
          (b.error != null && a.error != b.error) ||
          (b.saved && a.settings.thresholds != b.settings.thresholds),
      listener: (context, state) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor:
              state.error == null ? AppColors.navy : AppColors.warningText,
          content: Text(state.error ?? 'Settings saved'),
        ));
      },
      child: PageBody(
        title: mobile ? 'Profile' : 'Settings',
        maxWidth: 900,
        children: [
          if (user != null) _ProfileCard(user: user),
          if (mobile) ...[
            const SizedBox(height: AppSpacing.lg),
            SectionCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.waves_outlined),
                    title: const Text('Marine weather'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.go(Routes.weather),
                  ),
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.insights_outlined),
                    title: const Text('Analytics'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.go(Routes.analytics),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          const _ThresholdsCard(),
          const SizedBox(height: AppSpacing.lg),
          const _MapWeatherCard(),
          const SizedBox(height: AppSpacing.lg),
          const _NotificationsCard(),
          const SizedBox(height: AppSpacing.lg),
          const _AboutCard(),
          const SizedBox(height: AppSpacing.lg),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.textPrimary),
            onPressed: () =>
                context.read<AuthBloc>().add(const AuthLogoutRequested()),
            icon: const Icon(Icons.logout),
            label: const Text('Sign out'),
          ),
        ],
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SectionCard(
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: AppColors.primarySoft,
            child: Text(
              user.name
                  .split(' ')
                  .where((p) => p.isNotEmpty)
                  .take(2)
                  .map((p) => p[0])
                  .join(),
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
                fontSize: 18,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(user.name, style: theme.textTheme.titleMedium),
                Text(user.email, style: theme.textTheme.bodySmall),
                const SizedBox(height: 4),
                Text(
                  [
                    user.role.label,
                    if (user.organization != null) user.organization
                  ].join(' · '),
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: AppColors.primary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ThresholdsCard extends StatefulWidget {
  const _ThresholdsCard();

  @override
  State<_ThresholdsCard> createState() => _ThresholdsCardState();
}

class _ThresholdsCardState extends State<_ThresholdsCard> {
  late final TextEditingController _interval;
  late final TextEditingController _stale;
  late final TextEditingController _offline;

  @override
  void initState() {
    super.initState();
    final t = context.read<SettingsCubit>().state.settings.thresholds;
    _interval = TextEditingController(text: '${t.expectedInterval.inMinutes}');
    _stale = TextEditingController(text: '${t.staleAfter.inMinutes}');
    _offline = TextEditingController(text: '${t.offlineAfter.inMinutes}');
  }

  @override
  void dispose() {
    _interval.dispose();
    _stale.dispose();
    _offline.dispose();
    super.dispose();
  }

  void _save() {
    int? m(TextEditingController c) => int.tryParse(c.text.trim());
    final values = [m(_interval), m(_stale), m(_offline)];
    if (values.any((v) => v == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Enter whole minutes for each threshold.')),
      );
      return;
    }
    context.read<SettingsCubit>().updateThresholds(StatusThresholds(
          expectedInterval: Duration(minutes: values[0]!),
          staleAfter: Duration(minutes: values[1]!),
          offlineAfter: Duration(minutes: values[2]!),
        ));
  }

  @override
  Widget build(BuildContext context) {
    Widget field(String label, String help, TextEditingController c) =>
        SizedBox(
          width: 220,
          child: TextField(
            controller: c,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: label,
              helperText: help,
              suffixText: 'min',
            ),
          ),
        );
    return SectionCard(
      title: 'Vessel status thresholds',
      subtitle: 'A vessel is never marked offline just for being between '
          'scheduled reports. Emergency status is only cleared by an operator.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.md,
            children: [
              field('Expected interval', 'Idle GPS reporting', _interval),
              field('Stale after', 'Position outdated', _stale),
              field('Offline after', 'Comms failure presumed', _offline),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton(onPressed: _save, child: const Text('Save thresholds')),
        ],
      ),
    );
  }
}

class _MapWeatherCard extends StatelessWidget {
  const _MapWeatherCard();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SettingsCubit, SettingsState>(
      builder: (context, state) {
        final s = state.settings;
        final cubit = context.read<SettingsCubit>();
        return SectionCard(
          title: 'Map & marine weather',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Default search radius: ${s.defaultRadiusKm.round()} km'),
              Slider(
                value: s.defaultRadiusKm,
                min: AppConstants.minSearchRadiusKm,
                max: AppConstants.maxSearchRadiusKm,
                divisions: (AppConstants.maxSearchRadiusKm -
                        AppConstants.minSearchRadiusKm)
                    .round(),
                label: '${s.defaultRadiusKm.round()} km',
                onChanged: (v) => cubit.setDefaultRadius(v.roundToDouble()),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Query forecast points on the radius circle'),
                subtitle: const Text('Applies the next time you sign in'),
                value: s.showNearbyWeatherSamples,
                onChanged: cubit.setNearbyWeatherSamples,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _NotificationsCard extends StatelessWidget {
  const _NotificationsCard();

  @override
  Widget build(BuildContext context) {
    final popups = context
        .select<SettingsCubit, bool>((c) => c.state.settings.emergencyPopups);
    return SectionCard(
      title: 'Notifications',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('Emergency pop-up alerts'),
            subtitle: const Text(
                'Show a dialog for every new SOS. The red emergency banner is '
                'always shown and cannot be disabled.'),
            value: popups,
            onChanged: context.read<SettingsCubit>().setEmergencyPopups,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Push notifications (when the app is closed) require a backend '
            'push service such as Firebase Cloud Messaging and are not '
            'configured in this build.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _AboutCard extends StatelessWidget {
  const _AboutCard();

  @override
  Widget build(BuildContext context) {
    final config = sl<AppConfig>();
    final map = sl<MapConfig>();
    return SectionCard(
      title: 'About ${AppConstants.appName}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Align(
            alignment: Alignment.centerLeft,
            child: AppLogo(height: 40),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Maritime emergency monitoring for small-scale fishermen in '
            'Indonesia. Vessel transmitters report GPS over LoRa to Ground '
            'Stations, which forward packets via MQTT to the BlueHorizon '
            'backend.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const Divider(height: AppSpacing.xl),
          const KeyValueRow(label: 'Version', value: '1.0.0'),
          KeyValueRow(
            label: 'Data source',
            value: switch (config.dataSourceMode) {
              DataSourceMode.mock =>
                'Simulator (synthetic vessels & telemetry)',
              DataSourceMode.broker =>
                'MQTT · ${config.brokerUri} · topic ${config.brokerTopic}',
              DataSourceMode.remote => 'Backend · ${config.apiBaseUrl}',
            },
            valueColor: config.hasServer ? null : AppColors.warningText,
          ),
          if (config.hasServer)
            KeyValueRow(
              label: 'Realtime',
              value: config.realtimeUri?.toString() ?? 'Not configured',
            ),
          KeyValueRow(
            label: 'Marine weather',
            value: sl<MarineWeatherRepository>().sourceName,
          ),
          KeyValueRow(
            label: 'Map',
            value: map.enabled
                ? 'MapLibre · OpenStreetMap data via ${Uri.tryParse(map.styleUrl)?.host ?? map.styleUrl}'
                : 'Disabled',
          ),
          KeyValueRow(
            label: 'Marine layers',
            value: [
              if (map.hasBathymetry)
                'Bathymetry: ${Uri.tryParse(map.bathymetryTileUrl)?.host}',
              if (map.hasSeamarks)
                'Seamarks: ${Uri.tryParse(map.seamarkTileUrl)?.host}',
            ].join(' · ').ifEmpty('None configured'),
          ),
        ],
      ),
    );
  }
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
