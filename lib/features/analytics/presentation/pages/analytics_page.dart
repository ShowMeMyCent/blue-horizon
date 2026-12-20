import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/page_body.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/widgets/charts.dart';
import '../../../dashboard/presentation/widgets/summary_cards.dart';
import '../../domain/analytics_report.dart';
import '../bloc/analytics_bloc.dart';

class AnalyticsPage extends StatelessWidget {
  const AnalyticsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => AnalyticsBloc(
        vessels: sl(),
        emergencies: sl(),
        settings: sl(),
      )..add(const AnalyticsRequested()),
      child: const _AnalyticsView(),
    );
  }
}

class _AnalyticsView extends StatelessWidget {
  const _AnalyticsView();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AnalyticsBloc, AnalyticsState>(
      builder: (context, state) {
        final report = state.report;
        return PageBody(
          title: 'Analytics',
          subtitle: 'Reporting, communication and emergency trends',
          children: [
            const _Filters(),
            const SizedBox(height: AppSpacing.lg),
            if (state.status == AnalyticsStatus.loading && report != null)
              const LinearProgressIndicator(minHeight: 2),
            ...switch ((state.status, report)) {
              (AnalyticsStatus.failure, _) => [
                  ErrorState(
                    message: state.error ?? 'Could not build analytics.',
                    onRetry: () => context
                        .read<AnalyticsBloc>()
                        .add(const AnalyticsRequested()),
                  ),
                ],
              (_, null) => const [SectionCard(child: SkeletonList(rows: 6))],
              (_, final AnalyticsReport r) => _charts(context, state, r),
            },
          ],
        );
      },
    );
  }

  List<Widget> _charts(
    BuildContext context,
    AnalyticsState state,
    AnalyticsReport r,
  ) {
    final type = state.filter.eventType;
    final availability = r.overallAvailability;
    return [
      LayoutBuilder(builder: (context, c) {
        final cols = c.maxWidth >= 900 ? 3 : 1;
        final w = (c.maxWidth - AppSpacing.md * (cols - 1)) / cols;
        return Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
          children: [
            SizedBox(
              width: w,
              child: StatCard(
                label: type.label,
                value: '${r.totalPackets}',
                icon: Icons.inbox_outlined,
                color: AppColors.primary,
                footnote: 'Received in range',
              ),
            ),
            SizedBox(
              width: w,
              child: StatCard(
                label: 'Communication availability',
                value: availability == null
                    ? '—'
                    : '${(availability * 100).toStringAsFixed(0)}%',
                icon: Icons.network_check_rounded,
                color: AppColors.success,
                footnote: 'Scheduled reports received vs expected',
              ),
            ),
            SizedBox(
              width: w,
              child: StatCard(
                label: 'Emergency events',
                value: '${r.totalEmergencies}',
                icon: Icons.sos_rounded,
                color: AppColors.emergency,
                footnote: 'By first SOS reception',
              ),
            ),
          ],
        );
      }),
      const SizedBox(height: AppSpacing.lg),
      ResponsiveRow(children: [
        SectionCard(
          title: 'Vessel activity',
          subtitle: 'Packets received per day',
          trailing: type == AnalyticsEventType.all
              ? const ChartLegend(items: [
                  ('GPS', AppColors.primary),
                  ('SOS', AppColors.emergency),
                ])
              : null,
          child: SimpleBarChart(
            bars: [
              for (final d in r.activity)
                BarDatum(Formatters.day(d.day), [
                  if (type != AnalyticsEventType.sos)
                    BarSegment(d.gps.toDouble(), AppColors.primary, 'GPS'),
                  if (type != AnalyticsEventType.gps)
                    BarSegment(d.sos.toDouble(), AppColors.emergency, 'SOS'),
                ]),
            ],
          ),
        ),
        SectionCard(
          title: 'Emergency event frequency',
          subtitle: 'New emergencies per day',
          child: SimpleBarChart(
            maxY: _niceMax(r.emergenciesPerDay.map((d) => d.value)),
            bars: [
              for (final d in r.emergenciesPerDay)
                BarDatum(Formatters.day(d.day), [
                  BarSegment(d.value, AppColors.emergency, 'Emergencies'),
                ]),
            ],
          ),
        ),
      ]),
      const SizedBox(height: AppSpacing.lg),
      ResponsiveRow(children: [
        SectionCard(
          title: 'Communication availability',
          subtitle: 'Share of expected scheduled reports received per day',
          child: SimpleBarChart(
            maxY: 1,
            formatY: (v) => '${(v * 100).round()}%',
            bars: [
              for (final d in r.availability)
                BarDatum(Formatters.day(d.day), [
                  BarSegment(d.value, AppColors.success, 'Availability'),
                ]),
            ],
          ),
        ),
        SectionCard(
          title: 'GPS reporting intervals',
          subtitle: 'Time between consecutive scheduled reports',
          child: SimpleBarChart(
            bars: [
              for (final b in r.intervals)
                BarDatum(b.label, [
                  BarSegment(
                    b.count.toDouble(),
                    b.withinSchedule ? AppColors.primary : AppColors.warning,
                    'Intervals',
                  ),
                ]),
            ],
          ),
        ),
      ]),
      const SizedBox(height: AppSpacing.lg),
      if (state.filter.deviceId == null)
        const SectionCard(
          child: EmptyState(
            icon: Icons.battery_charging_full_rounded,
            title: 'Battery and signal history',
            message: 'Select a single vessel to view battery voltage, '
                'RSSI and SNR over time.',
          ),
        )
      else
        ResponsiveRow(children: [
          SectionCard(
            title: 'Battery voltage',
            child: TimeSeriesChart(
              unit: 'V',
              decimals: 2,
              threshold: 3.6,
              points: [for (final p in r.battery) TimePoint(p.time, p.value)],
            ),
          ),
          SectionCard(
            title: 'LoRa RSSI',
            child: TimeSeriesChart(
              unit: 'dBm',
              decimals: 0,
              points: [for (final p in r.rssi) TimePoint(p.time, p.value)],
            ),
          ),
          SectionCard(
            title: 'LoRa SNR',
            child: TimeSeriesChart(
              unit: 'dB',
              points: [for (final p in r.snr) TimePoint(p.time, p.value)],
            ),
          ),
        ]),
    ];
  }

  static double _niceMax(Iterable<double> values) {
    final max = values.fold<double>(0, (a, b) => a > b ? a : b);
    return max < 3 ? 3 : max + 1;
  }
}

class _Filters extends StatelessWidget {
  const _Filters();

  static const _ranges = {
    '24 h': Duration(days: 1),
    '7 days': Duration(days: 7),
    '30 days': Duration(days: 30),
  };

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<AnalyticsBloc>();
    return BlocBuilder<AnalyticsBloc, AnalyticsState>(
      buildWhen: (a, b) => a.filter != b.filter || a.vessels != b.vessels,
      builder: (context, state) {
        final f = state.filter;
        final span = f.to.difference(f.from);
        final preset = _ranges.entries
            .where((e) => (e.value - span).inMinutes.abs() < 5)
            .firstOrNull
            ?.value;
        return Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 260,
              child: DropdownButtonFormField<String?>(
                value: f.deviceId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Vessel'),
                items: [
                  const DropdownMenuItem(
                      value: null, child: Text('All vessels')),
                  for (final v in state.vessels)
                    DropdownMenuItem(
                        value: v.deviceId,
                        child: Text('${v.name} · ${v.deviceId}')),
                ],
                onChanged: (id) => bloc
                    .add(AnalyticsRequested(f.copyWith(deviceId: () => id))),
              ),
            ),
            SizedBox(
              width: 200,
              child: DropdownButtonFormField<AnalyticsEventType>(
                value: f.eventType,
                decoration: const InputDecoration(labelText: 'Event type'),
                items: [
                  for (final t in AnalyticsEventType.values)
                    DropdownMenuItem(value: t, child: Text(t.label)),
                ],
                onChanged: (t) =>
                    bloc.add(AnalyticsRequested(f.copyWith(eventType: t))),
              ),
            ),
            SegmentedButton<Duration?>(
              showSelectedIcon: false,
              emptySelectionAllowed: true,
              segments: [
                for (final e in _ranges.entries)
                  ButtonSegment(value: e.value, label: Text(e.key)),
              ],
              selected: {if (preset != null) preset},
              onSelectionChanged: (s) {
                final d = s.firstOrNull;
                if (d == null) return;
                final now = DateTime.now().toUtc();
                bloc.add(AnalyticsRequested(
                    f.copyWith(from: now.subtract(d), to: now)));
              },
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.date_range_outlined, size: 18),
              label:
                  Text('${Formatters.day(f.from)} – ${Formatters.day(f.to)}'),
              onPressed: () async {
                final now = DateTime.now();
                final picked = await showDateRangePicker(
                  context: context,
                  firstDate: now.subtract(const Duration(days: 90)),
                  lastDate: now,
                  initialDateRange: DateTimeRange(
                    start: f.from.toLocal(),
                    end: f.to.toLocal(),
                  ),
                );
                if (picked == null) return;
                final end = DateTime(picked.end.year, picked.end.month,
                    picked.end.day, 23, 59, 59);
                bloc.add(AnalyticsRequested(f.copyWith(
                  from: picked.start.toUtc(),
                  to: (end.isAfter(now) ? now : end).toUtc(),
                )));
              },
            ),
          ],
        );
      },
    );
  }
}
