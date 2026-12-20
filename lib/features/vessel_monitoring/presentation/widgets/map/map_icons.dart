import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/status_style.dart';
import '../../../../../shared/models/vessel_status.dart';
import '../../../../marine_weather/presentation/widgets/direction_indicator.dart';
import 'map_geojson.dart';

/// Renders the map's icon images (PNG) once per app run. Icons are drawn at
/// [pixelRatio]; symbol layers use `iconSize: 1 / pixelRatio` so they stay
/// crisp on high-density screens.
abstract final class MapIcons {
  static const pixelRatio = 2.0;
  static Future<Map<String, Uint8List>>? _cache;

  static String arrow(FlowKind kind) => 'arrow-${kind.name}';
  static const userLocation = 'user-location';

  static Future<Map<String, Uint8List>> all() => _cache ??= _renderAll();

  static Future<Map<String, Uint8List>> _renderAll() async {
    final icons = <String, Uint8List>{};
    for (final s in VesselStatus.values) {
      for (final selected in [false, true]) {
        icons[MapGeoJson.vesselIcon(s, selected: selected)] =
            await _vessel(s, selected: selected);
      }
    }
    for (final k in FlowKind.values) {
      icons[arrow(k)] = await _arrow(k);
    }
    icons[userLocation] = await _userDot();
    return icons;
  }

  /// Pin with a status glyph; tip at the bottom centre (use
  /// `iconAnchor: 'bottom'`).
  static Future<Uint8List> _vessel(VesselStatus status,
      {required bool selected}) {
    final emphasis = selected || status == VesselStatus.emergency;
    final w = emphasis ? 40.0 : 32.0;
    return _render(Size(w, w * 1.3), (canvas, size) {
      final r = size.width / 2 - 2;
      final c = Offset(size.width / 2, r + 2);
      final pin = Path()
        ..addOval(Rect.fromCircle(center: c, radius: r))
        ..moveTo(c.dx - r * 0.55, c.dy + r * 0.8)
        ..lineTo(c.dx, size.height - 1)
        ..lineTo(c.dx + r * 0.55, c.dy + r * 0.8)
        ..close();
      canvas.drawShadow(pin, Colors.black, 2, false);
      canvas.drawPath(pin, Paint()..color = status.color);
      canvas.drawPath(
        pin,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = selected ? 3 : 2
          ..color = selected ? AppColors.navy : Colors.white,
      );
      final tp = TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: String.fromCharCode(status.icon.codePoint),
          style: TextStyle(
            fontSize: r * 1.1,
            fontFamily: status.icon.fontFamily,
            package: status.icon.fontPackage,
            color: Colors.white,
          ),
        ),
      )..layout();
      tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
    });
  }

  /// Arrow pointing north on a white disc; rotated by the layer to the
  /// travel bearing. Styles mirror [DirectionIndicator]: wind solid, waves
  /// with a chevron, current dashed — distinguishable without colour.
  static Future<Uint8List> _arrow(FlowKind kind) {
    return _render(const Size(26, 26), (canvas, size) {
      final c = size.center(Offset.zero);
      final r = size.width / 2 - 1;
      canvas.drawCircle(c, r, Paint()..color = Colors.white.withOpacity(0.92));
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = kind.color,
      );
      final p = Paint()
        ..color = kind.color
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      final tail = c.translate(0, r * 0.62);
      final tip = c.translate(0, -r * 0.35);
      switch (kind) {
        case FlowKind.wind:
          canvas.drawLine(tail, tip, p);
        case FlowKind.wave:
          canvas.drawLine(tail, tip, p);
          canvas.drawPath(
            Path()
              ..moveTo(c.dx - r * 0.3, c.dy + r * 0.25)
              ..lineTo(c.dx, c.dy - r * 0.02)
              ..lineTo(c.dx + r * 0.3, c.dy + r * 0.25),
            p,
          );
        case FlowKind.current:
          for (var y = tail.dy; y > tip.dy; y -= 6) {
            canvas.drawLine(
                Offset(c.dx, y), Offset(c.dx, math.max(y - 3, tip.dy)), p);
          }
      }
      canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy - r * 0.78)
          ..lineTo(c.dx - r * 0.32, c.dy - r * 0.22)
          ..lineTo(c.dx + r * 0.32, c.dy - r * 0.22)
          ..close(),
        Paint()..color = kind.color,
      );
    });
  }

  static Future<Uint8List> _userDot() {
    return _render(const Size(20, 20), (canvas, size) {
      final c = size.center(Offset.zero);
      canvas.drawCircle(
          c, 9, Paint()..color = AppColors.secondary.withOpacity(0.25));
      canvas.drawCircle(c, 6, Paint()..color = Colors.white);
      canvas.drawCircle(c, 4.5, Paint()..color = AppColors.secondary);
    });
  }

  static Future<Uint8List> _render(
    Size logical,
    void Function(Canvas canvas, Size size) paint,
  ) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(pixelRatio);
    paint(canvas, logical);
    final image = await recorder.endRecording().toImage(
          (logical.width * pixelRatio).ceil(),
          (logical.height * pixelRatio).ceil(),
        );
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    return bytes!.buffer.asUint8List();
  }
}
