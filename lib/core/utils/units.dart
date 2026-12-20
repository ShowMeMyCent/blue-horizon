/// Speed unit normalisation. Providers report speeds in different units; the
/// app displays knots, the maritime convention.
abstract final class Units {
  static const knots = 'kn';

  /// Converts [value] expressed in [unit] (as reported by the provider) into
  /// knots. Returns `null` when the unit is unknown, so the caller keeps the
  /// original value instead of showing a wrong number.
  static double? toKnots(double value, String unit) {
    switch (unit.trim().toLowerCase()) {
      case 'kn':
      case 'kt':
      case 'knots':
        return value;
      case 'km/h':
      case 'kmh':
        return value / 1.852;
      case 'm/s':
      case 'ms':
        return value * 1.943844;
      case 'mp/h':
      case 'mph':
        return value * 0.868976;
    }
    return null;
  }
}
