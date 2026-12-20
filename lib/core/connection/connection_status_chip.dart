import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../di/injector.dart';
import '../mqtt/broker_maritime_backend.dart';
import '../realtime/realtime_gateway.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../utils/formatters.dart';
import 'connection_bloc.dart';

extension SystemHealthStyle on SystemHealth {
  Color get color => switch (this) {
        SystemHealth.healthy => AppColors.success,
        SystemHealth.degraded => AppColors.warning,
        SystemHealth.down => AppColors.offline,
      };

  String get label => switch (this) {
        SystemHealth.healthy => 'Live',
        SystemHealth.degraded => 'Degraded',
        SystemHealth.down => 'Offline',
      };
}

/// Realtime link health; tap for backend, internet and Ground Station
/// details and a manual reconnect.
class ConnectionStatusChip extends StatelessWidget {
  const ConnectionStatusChip({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ConnectionBloc, SystemConnectionState>(
      builder: (context, state) {
        final health = state.health;
        final dot = Container(
          width: 8,
          height: 8,
          decoration:
              BoxDecoration(color: health.color, shape: BoxShape.circle),
        );
        return Tooltip(
          message: 'System connection: ${health.label}',
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: () => showDialog<void>(
              context: context,
              builder: (_) => BlocProvider.value(
                value: context.read<ConnectionBloc>(),
                child: const ConnectionDetailsDialog(),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: compact
                  ? dot
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        dot,
                        const SizedBox(width: 6),
                        Text(
                          health.label,
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }
}

class ConnectionDetailsDialog extends StatelessWidget {
  const ConnectionDetailsDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ConnectionBloc, SystemConnectionState>(
      builder: (context, state) {
        final theme = Theme.of(context);
        final now = DateTime.now().toUtc();
        return AlertDialog(
          title: const Text('System connection'),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Row('Backend realtime link', state.link.label,
                    ok: state.link == RealtimeLinkState.connected),
                _Row(
                  'Internet',
                  switch (state.internet) {
                    InternetStatus.online => 'Online',
                    InternetStatus.offline => 'Offline',
                    InternetStatus.unknown => 'Unknown',
                  },
                  ok: state.internet != InternetStatus.offline,
                ),
                if (sl.isRegistered<BrokerMaritimeBackend>())
                  ..._brokerRows(sl<BrokerMaritimeBackend>(), theme),
                const Divider(height: AppSpacing.xl),
                Text('Ground Stations', style: theme.textTheme.titleSmall),
                const SizedBox(height: AppSpacing.xs),
                if (state.groundStations.isEmpty)
                  Text('No Ground Station data.',
                      style: theme.textTheme.bodySmall),
                for (final s in state.groundStations)
                  _Row(
                    s.name,
                    s.online
                        ? 'Online'
                            '${s.lastSeenAt == null ? '' : ' · seen ${Formatters.relative(s.lastSeenAt!, now: now)}'}'
                        : 'Offline',
                    ok: s.online,
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => context
                  .read<ConnectionBloc>()
                  .add(const ConnectionReconnectRequested()),
              child: const Text('Reconnect'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }
}

List<Widget> _brokerRows(BrokerMaritimeBackend b, ThemeData theme) => [
      _Row(
        'MQTT ${b.uri.host} · ${b.topic}',
        '${b.receivedMessages} received',
        ok: b.ignoredMessages == 0,
      ),
      if (b.ignoredMessages > 0)
        Padding(
          padding: const EdgeInsets.only(left: 24, bottom: 4),
          child: Text(
            '${b.ignoredMessages} ignored · last: ${b.lastIgnoredReason}',
            style: theme.textTheme.bodySmall,
          ),
        ),
    ];

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {required this.ok});

  final String label;
  final String value;
  final bool ok;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(
            ok ? Icons.check_circle : Icons.error_outline,
            size: 16,
            color: ok ? AppColors.success : AppColors.warning,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(label)),
          Text(value, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}
