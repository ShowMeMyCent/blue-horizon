import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_colors.dart';

const _axisStyle = TextStyle(fontSize: 11, color: AppColors.textSecondary);
const _tooltipStyle = TextStyle(
  color: Colors.white,
  fontSize: 12,
  fontWeight: FontWeight.w600,
);

FlGridData _grid() => FlGridData(
      drawVerticalLine: false,
      getDrawingHorizontalLine: (_) =>
          const FlLine(color: AppColors.border, strokeWidth: 1),
    );

AxisTitles _leftAxis({double reserved = 40, String Function(double)? format}) =>
    AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: reserved,
        getTitlesWidget: (value, meta) {
          if (value == meta.max || value == meta.min && value != 0) {
            return const SizedBox.shrink();
          }
          return Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Text(
              format?.call(value) ?? meta.formattedValue,
              style: _axisStyle,
              textAlign: TextAlign.right,
            ),
          );
        },
      ),
    );

const _hidden = AxisTitles(sideTitles: SideTitles(showTitles: false));

class TimePoint {
  const TimePoint(this.time, this.value);
  final DateTime time;
  final double value;
}

/// Single-series line over time. The card title names the series, so no
/// legend is drawn.
class TimeSeriesChart extends StatelessWidget {
  const TimeSeriesChart({
    super.key,
    required this.points,
    required this.unit,
    this.color = AppColors.primary,
    this.minY,
    this.maxY,
    this.height = 200,
    this.decimals = 1,
    this.threshold,
  });

  final List<TimePoint> points;
  final String unit;
  final Color color;
  final double? minY;
  final double? maxY;
  final double height;
  final int decimals;

  /// Optional dashed reference line (e.g. low-battery level).
  final double? threshold;

  @override
  Widget build(BuildContext context) {
    if (points.length < 2) {
      return SizedBox(
        height: height,
        child: const Center(
          child: Text('Not enough data points', style: _axisStyle),
        ),
      );
    }
    final t0 = points.first.time.millisecondsSinceEpoch.toDouble();
    final span = points.last.time.millisecondsSinceEpoch - t0;
    final multiDay = span > const Duration(hours: 30).inMilliseconds;
    final xFormat = multiDay ? DateFormat('dd MMM') : DateFormat('HH:mm');
    final tooltipFormat = DateFormat('dd MMM HH:mm');

    return SizedBox(
      height: height,
      child: LineChart(
        LineChartData(
          minY: minY,
          maxY: maxY,
          gridData: _grid(),
          borderData: FlBorderData(show: false),
          extraLinesData: threshold == null
              ? null
              : ExtraLinesData(horizontalLines: [
                  HorizontalLine(
                    y: threshold!,
                    color: AppColors.textSecondary,
                    strokeWidth: 1,
                    dashArray: [4, 4],
                  ),
                ]),
          titlesData: FlTitlesData(
            topTitles: _hidden,
            rightTitles: _hidden,
            leftTitles: _leftAxis(),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 24,
                interval: math.max(1, span / 4),
                getTitlesWidget: (value, meta) {
                  if (value == meta.max || value == meta.min) {
                    return const SizedBox.shrink();
                  }
                  final t = DateTime.fromMillisecondsSinceEpoch(value.round())
                      .toLocal();
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(xFormat.format(t), style: _axisStyle),
                  );
                },
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => AppColors.navy,
              getTooltipItems: (spots) => [
                for (final s in spots)
                  LineTooltipItem(
                    '${s.y.toStringAsFixed(decimals)} $unit\n',
                    _tooltipStyle,
                    children: [
                      TextSpan(
                        text: tooltipFormat.format(
                            DateTime.fromMillisecondsSinceEpoch(s.x.round())
                                .toLocal()),
                        style: _tooltipStyle.copyWith(
                          fontWeight: FontWeight.w400,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: [
                for (final p in points)
                  FlSpot(p.time.millisecondsSinceEpoch.toDouble(), p.value),
              ],
              color: color,
              barWidth: 2,
              dotData: const FlDotData(show: false),
            ),
          ],
        ),
      ),
    );
  }
}

class BarSegment {
  const BarSegment(this.value, this.color, this.label);
  final double value;
  final Color color;
  final String label;
}

class BarDatum {
  const BarDatum(this.label, this.segments);
  final String label;
  final List<BarSegment> segments;

  double get total => segments.fold(0, (a, s) => a + s.value);
}

/// Vertical bars, optionally stacked. Pass [legend] when there is more than
/// one series.
class SimpleBarChart extends StatelessWidget {
  const SimpleBarChart({
    super.key,
    required this.bars,
    this.unit = '',
    this.height = 200,
    this.maxY,
    this.decimals = 0,
    this.formatY,
  });

  final List<BarDatum> bars;
  final String unit;
  final double height;
  final double? maxY;
  final int decimals;
  final String Function(double)? formatY;

  @override
  Widget build(BuildContext context) {
    if (bars.isEmpty) {
      return SizedBox(
        height: height,
        child: const Center(child: Text('No data', style: _axisStyle)),
      );
    }
    final peak = bars.map((b) => b.total).fold<double>(0, math.max);
    final top = maxY ?? (peak <= 0 ? 1 : peak * 1.15);
    return SizedBox(
      height: height,
      child: LayoutBuilder(builder: (context, constraints) {
        final width = math.min(
          28.0,
          math.max(6.0, constraints.maxWidth / bars.length * 0.55),
        );
        return BarChart(
          BarChartData(
            maxY: top,
            gridData: _grid(),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles: _hidden,
              rightTitles: _hidden,
              leftTitles: _leftAxis(format: formatY),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 24,
                  getTitlesWidget: (value, meta) {
                    final i = value.toInt();
                    // Thin out labels on dense charts.
                    final step = (bars.length / 8).ceil();
                    if (i < 0 || i >= bars.length || i % step != 0) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(bars[i].label, style: _axisStyle),
                    );
                  },
                ),
              ),
            ),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => AppColors.navy,
                getTooltipItem: (group, groupIndex, rod, rodIndex) {
                  final b = bars[group.x];
                  final lines = b.segments
                      .map((s) =>
                          '${s.label}: ${formatY?.call(s.value) ?? s.value.toStringAsFixed(decimals)}$unit')
                      .join('\n');
                  return BarTooltipItem('${b.label}\n', _tooltipStyle,
                      children: [
                        TextSpan(
                          text: lines,
                          style: _tooltipStyle.copyWith(
                              fontWeight: FontWeight.w400),
                        ),
                      ]);
                },
              ),
            ),
            barGroups: [
              for (final (i, b) in bars.indexed)
                BarChartGroupData(
                  x: i,
                  barRods: [
                    BarChartRodData(
                      toY: b.total,
                      width: width,
                      color: b.segments.length == 1
                          ? b.segments.first.color
                          : null,
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(4)),
                      rodStackItems:
                          b.segments.length < 2 ? const [] : _stack(b.segments),
                    ),
                  ],
                ),
            ],
          ),
        );
      }),
    );
  }

  static List<BarChartRodStackItem> _stack(List<BarSegment> segments) {
    var from = 0.0;
    return [
      for (final s in segments)
        BarChartRodStackItem(from, from += s.value, s.color),
    ];
  }
}

class ChartLegend extends StatelessWidget {
  const ChartLegend({super.key, required this.items});

  final List<(String, Color)> items;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 16,
      runSpacing: 4,
      children: [
        for (final (label, color) in items)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 6),
              Text(label, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
      ],
    );
  }
}
