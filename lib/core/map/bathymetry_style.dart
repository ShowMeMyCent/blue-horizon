/// Depth-band styling for a vector bathymetry source whose polygons carry a
/// numeric depth (metres, negative below sea level) — e.g. MapTiler's
/// `ocean` tileset, source-layer `contour`, field `depth`.
///
/// Follows "Styling Oceans with Bathymetry in MapLibre" (A. H., 2023): a
/// `step` expression over depth, colours ramped from a shallow to a deep
/// blue, and the base style's water layer tinted one shade lighter than the
/// shallowest band so coastal water (< 50 m, absent from the source) and
/// lakes are still coloured.
abstract final class BathymetryStyle {
  /// Band boundaries in metres, deepest first (as `step` requires
  /// ascending input values).
  static const breaks = [-6000, -5000, -4000, -3000, -2000, -1000, -500, -200];

  /// Colours for the `step` output: index 0 is deeper than the first break,
  /// the last applies from −200 m up to the shoreline.
  static List<String> ramp(String shallow, String deep) {
    final n = breaks.length; // n + 1 colours
    return [
      for (var i = 0; i <= n; i++) _mix(deep, shallow, i / n),
    ];
  }

  /// MapLibre `fill-color` expression.
  static List<Object> fillColor({
    required String shallow,
    required String deep,
    String field = 'depth',
  }) {
    final colors = ramp(shallow, deep);
    return [
      'step',
      ['get', field],
      colors.first,
      for (var i = 0; i < breaks.length; i++) ...[breaks[i], colors[i + 1]],
    ];
  }

  /// One step lighter than [shallow], for the base style's water layer.
  static String waterColor(String shallow) => _mix(shallow, '#ffffff', 0.25);

  static String _mix(String a, String b, double t) {
    int ch(String hex, int i) =>
        int.parse(_norm(hex).substring(1 + i * 2, 3 + i * 2), radix: 16);
    final parts = [
      for (var i = 0; i < 3; i++)
        (ch(a, i) + (ch(b, i) - ch(a, i)) * t)
            .round()
            .clamp(0, 255)
            .toRadixString(16)
            .padLeft(2, '0'),
    ];
    return '#${parts.join()}';
  }

  /// Accepts `#rgb` or `#rrggbb`.
  static String _norm(String hex) {
    final h = hex.trim().toLowerCase();
    if (h.length == 4) {
      return '#${h[1]}${h[1]}${h[2]}${h[2]}${h[3]}${h[3]}';
    }
    if (!RegExp(r'^#[0-9a-f]{6}$').hasMatch(h)) {
      throw FormatException('Expected a #rrggbb colour', hex);
    }
    return h;
  }
}
