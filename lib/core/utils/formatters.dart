import 'package:intl/intl.dart';

abstract final class Formatters {
  static final _dateTime = DateFormat('dd MMM yyyy, HH:mm');
  static final _dateTimeSeconds = DateFormat('dd MMM yyyy, HH:mm:ss');
  static final _time = DateFormat('HH:mm');
  static final _day = DateFormat('dd MMM');
  static final _clock = DateFormat('EEE, dd MMM yyyy · HH:mm:ss');

  /// Local-time timestamp with an explicit UTC offset label.
  static String dateTime(DateTime t, {bool seconds = false}) {
    final local = t.toLocal();
    final f = seconds ? _dateTimeSeconds : _dateTime;
    return '${f.format(local)} ${utcOffset(local)}';
  }

  static String time(DateTime t) => _time.format(t.toLocal());
  static String day(DateTime t) => _day.format(t.toLocal());
  static String clock(DateTime t) => _clock.format(t.toLocal());

  static String utcOffset(DateTime local) {
    final offset = local.timeZoneOffset;
    final sign = offset.isNegative ? '-' : '+';
    final h = offset.inHours.abs();
    final m = offset.inMinutes.abs() % 60;
    return m == 0 ? 'UTC$sign$h' : 'UTC$sign$h:${m.toString().padLeft(2, '0')}';
  }

  /// "just now", "12 min ago", "3 h 10 min ago", "2 d ago".
  static String relative(DateTime t, {required DateTime now}) {
    final diff = now.difference(t);
    if (diff.isNegative || diff.inSeconds < 45) return 'just now';
    return '${duration(diff)} ago';
  }

  static String duration(Duration d) {
    if (d.inMinutes < 60) return '${d.inMinutes.clamp(1, 59)} min';
    if (d.inHours < 24) {
      final m = d.inMinutes % 60;
      return m == 0 ? '${d.inHours} h' : '${d.inHours} h $m min';
    }
    return '${d.inDays} d';
  }

  /// Decimal degrees with hemisphere, e.g. "8.52310° S, 111.78022° E".
  static String coordinates(double lat, double lon) {
    final ns = lat < 0 ? 'S' : 'N';
    final ew = lon < 0 ? 'W' : 'E';
    return '${lat.abs().toStringAsFixed(5)}° $ns, '
        '${lon.abs().toStringAsFixed(5)}° $ew';
  }

  static String number(double? v, {int digits = 1, String fallback = '—'}) =>
      v == null ? fallback : v.toStringAsFixed(digits);
}
