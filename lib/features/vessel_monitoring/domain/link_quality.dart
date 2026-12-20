enum Quality {
  good,
  fair,
  poor;

  String get label => switch (this) {
        good => 'Good',
        fair => 'Fair',
        poor => 'Weak',
      };
}

/// Rough LoRa link / battery classification for operator display. Tune to
/// the deployed radio configuration (spreading factor, bandwidth).
abstract final class LinkQuality {
  static Quality? rssi(int? dbm) {
    if (dbm == null) return null;
    if (dbm >= -90) return Quality.good;
    if (dbm >= -110) return Quality.fair;
    return Quality.poor;
  }

  static Quality? snr(double? db) {
    if (db == null) return null;
    if (db >= 5) return Quality.good;
    if (db >= -5) return Quality.fair;
    return Quality.poor;
  }

  /// Single-cell Li-ion transmitter battery.
  static Quality? battery(double? volts) {
    if (volts == null) return null;
    if (volts >= 3.8) return Quality.good;
    if (volts >= 3.6) return Quality.fair;
    return Quality.poor;
  }
}
