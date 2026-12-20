/// Effective operational status of a vessel as shown to operators.
enum VesselStatus {
  /// Reporting within the expected interval (or awaiting the next scheduled
  /// report).
  normal,

  /// An SOS has been received and the emergency is not yet resolved.
  emergency,

  /// The last report is older than the stale threshold; the position may be
  /// outdated but communication failure is not yet presumed.
  stale,

  /// No report for longer than the offline threshold, or never reported:
  /// presumed communication failure.
  offline;

  String get label => switch (this) {
        normal => 'Normal',
        emergency => 'Emergency',
        stale => 'Stale',
        offline => 'Offline',
      };

  /// Sort priority for operator lists: emergencies first.
  int get priority => switch (this) {
        emergency => 0,
        offline => 1,
        stale => 2,
        normal => 3,
      };
}

/// Status reported by the transmitter itself inside a packet.
enum ReportedDeviceStatus {
  normal,
  emergency;

  static ReportedDeviceStatus parse(String? raw) =>
      raw?.toUpperCase() == 'EMERGENCY' || raw?.toUpperCase() == 'SOS'
          ? emergency
          : normal;

  String get wireValue => name.toUpperCase();
}
