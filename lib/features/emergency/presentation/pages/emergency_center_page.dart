import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/di/injector.dart';
import '../../../../core/mock/mock_fleet.dart';
import '../../../../core/mock/mock_maritime_backend.dart';
import '../../../../core/routing/routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/now_builder.dart';
import '../../../../core/widgets/page_body.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/models/emergency_event.dart';
import '../bloc/emergency_bloc.dart';
import '../widgets/emergency_list_tile.dart';

/// Web: Emergency Center. Mobile: Alerts screen.
class EmergencyCenterPage extends StatelessWidget {
  const EmergencyCenterPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<EmergencyBloc, EmergencyState>(
      buildWhen: (a, b) =>
          a.events != b.events ||
          a.loadStatus != b.loadStatus ||
          a.error != b.error,
      builder: (context, state) {
        return PageBody(
          title: 'Emergency Center',
          subtitle: 'SOS alerts and handling workflow · last 30 days',
          actions: [
            IconButton(
              tooltip: 'Refresh',
              onPressed: () => context
                  .read<EmergencyBloc>()
                  .add(const EmergencyRefreshRequested()),
              icon: const Icon(Icons.refresh),
            ),
            if (sl<AppConfig>().isMock) const _SimulateSosButton(),
          ],
          children: switch (state.loadStatus) {
            EmergencyLoadStatus.initial ||
            EmergencyLoadStatus.loading =>
              const [
                SectionCard(child: SkeletonList(rows: 4)),
              ],
            EmergencyLoadStatus.failure => [
                ErrorState(
                  message: state.error ?? 'Could not load emergencies.',
                  onRetry: () => context
                      .read<EmergencyBloc>()
                      .add(const EmergencyMonitoringStarted()),
                ),
              ],
            EmergencyLoadStatus.ready => [
                _Section(
                  title: 'Active emergencies (${state.open.length})',
                  events: state.open,
                  emphasized: state.open.isNotEmpty,
                  empty: const EmptyState(
                    icon: Icons.verified_outlined,
                    title: 'No active emergencies',
                    message: 'New SOS alerts appear here immediately.',
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                _Section(
                  title: 'Previous emergency events (${state.history.length})',
                  events: state.history,
                  empty: const EmptyState(
                    icon: Icons.history,
                    title: 'No resolved emergencies in this period',
                  ),
                ),
              ],
          },
        );
      },
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.events,
    required this.empty,
    this.emphasized = false,
  });

  final String title;
  final List<EmergencyEvent> events;
  final Widget empty;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: title,
      borderColor: emphasized ? AppColors.emergency : null,
      child: events.isEmpty
          ? empty
          : NowBuilder(
              builder: (context, now) => Column(
                children: [
                  for (final e in events)
                    EmergencyListTile(
                      event: e,
                      now: now,
                      onTap: () => context.push(Routes.emergencyDetail(e.id)),
                    ),
                ],
              ),
            ),
    );
  }
}

/// SIMULATION ONLY: lets testers exercise the SOS flow end-to-end.
class _SimulateSosButton extends StatelessWidget {
  const _SimulateSosButton();

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      builder: (context, controller, _) => OutlinedButton.icon(
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
        icon: const Icon(Icons.science_outlined, size: 18),
        label: const Text('Simulate SOS'),
      ),
      menuChildren: [
        for (final v in MockFleet.vessels.where((v) => v.transmitsLive))
          MenuItemButton(
            onPressed: () => sl<MockMaritimeBackend>().triggerSos(v.deviceId),
            child: Text('${v.name} · ${v.deviceId}'),
          ),
      ],
    );
  }
}
