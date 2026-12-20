import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/geo.dart';
import '../../domain/marine_conditions.dart';

enum FlowKind {
  wind(AppColors.wind, 'Wind'),
  wave(AppColors.wave, 'Waves'),
  current(AppColors.current, 'Current');

  const FlowKind(this.color, this.label);

  final Color color;
  final String label;
}

/// Human-readable bearing, explicit about the convention, e.g.
/// "from SW · 225°" or "towards E · 90°".
String describeBearing(Bearing bearing) {
  final d = bearing.degrees;
  if (d == null) return 'Direction unavailable';
  final prefix =
      bearing.convention == DirectionConvention.from ? 'from' : 'towards';
  return '$prefix ${Geo.cardinal(d)} · ${Geo.normalizeBearing(d).round()}°';
}

/// Mini compass: north tick at the top, arrow pointing in the direction the
/// flow travels. Each [FlowKind] has its own colour and arrow style (solid,
/// double chevron, dashed) so they stay distinguishable without colour.
class DirectionIndicator extends StatelessWidget {
  const DirectionIndicator({
    super.key,
    required this.bearing,
    required this.kind,
    this.size = 44,
  });

  final Bearing bearing;
  final FlowKind kind;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '${kind.label} ${describeBearing(bearing)}',
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _CompassPainter(
            travelDegrees: bearing.travelDegrees,
            kind: kind,
          ),
        ),
      ),
    );
  }
}

class _CompassPainter extends CustomPainter {
  _CompassPainter({required this.travelDegrees, required this.kind});

  final double? travelDegrees;
  final FlowKind kind;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 1;

    canvas.drawCircle(c, r, Paint()..color = AppColors.background);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = AppColors.border,
    );
    // North tick.
    canvas.drawLine(
      Offset(c.dx, c.dy - r),
      Offset(c.dx, c.dy - r + 5),
      Paint()
        ..color = AppColors.textSecondary
        ..strokeWidth = 1.5,
    );

    final deg = travelDegrees;
    if (deg == null) {
      final p = Paint()
        ..color = AppColors.offline
        ..strokeWidth = 2;
      canvas.drawLine(c.translate(-4, 0), c.translate(4, 0), p);
      return;
    }

    canvas.save();
    canvas.translate(c.dx, c.dy);
    // Screen y grows downwards: rotating by the bearing (clockwise from
    // north) maps an arrow drawn pointing "up" to the geographic bearing.
    canvas.rotate(deg * math.pi / 180);
    final paint = Paint()
      ..color = kind.color
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final tail = Offset(0, r * 0.62);
    final tip = Offset(0, -r * 0.7);

    switch (kind) {
      case FlowKind.wind:
        canvas.drawLine(tail, tip, paint);
      case FlowKind.wave:
        canvas.drawLine(tail, tip, paint);
        _chevron(canvas, tip.translate(0, r * 0.32), r * 0.3, paint);
      case FlowKind.current:
        const dash = 4.0;
        for (var y = tail.dy; y > tip.dy; y -= dash * 2) {
          canvas.drawLine(
            Offset(0, y),
            Offset(0, math.max(y - dash, tip.dy)),
            paint,
          );
        }
    }
    final head = Path()
      ..moveTo(tip.dx, tip.dy - 2)
      ..lineTo(-r * 0.28, tip.dy + r * 0.32)
      ..lineTo(r * 0.28, tip.dy + r * 0.32)
      ..close();
    canvas.drawPath(head, Paint()..color = kind.color);
    canvas.restore();
  }

  void _chevron(Canvas canvas, Offset at, double w, Paint paint) {
    final path = Path()
      ..moveTo(at.dx - w, at.dy + w)
      ..lineTo(at.dx, at.dy)
      ..lineTo(at.dx + w, at.dy + w);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_CompassPainter old) =>
      old.travelDegrees != travelDegrees || old.kind != kind;
}
