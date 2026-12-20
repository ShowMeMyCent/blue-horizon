import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/layout/breakpoints.dart';
import '../../../../core/routing/routes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/page_body.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../../shared/models/vessel.dart';
import '../../../vessel_monitoring/presentation/bloc/vessel_bloc.dart';
import '../../../vessel_monitoring/presentation/widgets/map/map_legend.dart';
import '../../../vessel_monitoring/presentation/widgets/map/vessel_map.dart';
import '../widgets/latest_alerts_card.dart';
import '../widgets/recent_activity_card.dart';
import '../widgets/summary_cards.dart';
import '../widgets/system_status_card.dart';
import '../widgets/weather_highlight_card.dart';

/// Web: overview dashboard. Mobile: Home screen.
class OverviewPage extends StatelessWidget {
  const OverviewPage({super.key});

  @override
  Widget build(BuildContext context) {
    final mobile = context.isMobile;
    final summary = SummaryCards(
      onEmergencyTap: () => context.go(Routes.emergency),
    );
    final updated =
        context.select<VesselBloc, DateTime?>((b) => b.state.evaluatedAt);
    final subtitle = updated == null
        ? 'Loading fleet…'
        : 'Status evaluated ${Formatters.time(updated)}';

    if (mobile) {
      return PageBody(
        title: 'Home',
        subtitle: subtitle,
        children: const [
          _SummaryHolder(),
          SizedBox(height: AppSpacing.lg),
          LatestAlertsCard(limit: 3),
          SizedBox(height: AppSpacing.lg),
          SystemStatusCard(),
          SizedBox(height: AppSpacing.lg),
          WeatherHighlightCard(),
          SizedBox(height: AppSpacing.lg),
          RecentActivityCard(limit: 6),
        ],
      );
    }
    return PageBody(
      title: 'Overview',
      subtitle: subtitle,
      children: [
        summary,
        const SizedBox(height: AppSpacing.lg),
        const ResponsiveRow(
          flex: [3, 2],
          children: [_LiveMapCard(), LatestAlertsCard()],
        ),
        const SizedBox(height: AppSpacing.lg),
        const ResponsiveRow(
          flex: [3, 2],
          children: [RecentActivityCard(), SystemStatusCard()],
        ),
      ],
    );
  }
}

class _SummaryHolder extends StatelessWidget {
  const _SummaryHolder();

  @override
  Widget build(BuildContext context) =>
      SummaryCards(onEmergencyTap: () => context.go(Routes.emergency));
}

class _LiveMapCard extends StatelessWidget {
  const _LiveMapCard();

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Live vessel map',
      subtitle: 'Last known positions',
      trailing: TextButton(
        onPressed: () => context.go(Routes.vessels),
        child: const Text('Open monitoring'),
      ),
      child: SizedBox(
        height: 380,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          child: Stack(
            children: [
              BlocSelector<VesselBloc, VesselState, List<TrackedVessel>>(
                selector: (s) => s.vessels.values.toList(),
                builder: (context, vessels) => VesselMap(
                  vessels: vessels,
                  showControls: false,
                  onVesselTap: (id) {
                    context.read<VesselBloc>().add(VesselSelected(id));
                    context.go(Routes.vessels);
                  },
                ),
              ),
              const Positioned(left: 8, bottom: 8, child: MapLegend()),
            ],
          ),
        ),
      ),
    );
  }
}
