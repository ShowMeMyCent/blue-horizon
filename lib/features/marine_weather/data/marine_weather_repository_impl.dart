import '../../../core/utils/clock.dart';
import '../../../core/utils/geo.dart';
import '../domain/marine_conditions.dart';
import 'marine_weather_data_source.dart';

/// Caches forecasts per ~5 km cell (matching model resolution) for [ttl] and
/// coalesces concurrent requests for the same cell, so moving between
/// vessels or nudging the radius does not hammer the provider.
class MarineWeatherRepositoryImpl implements MarineWeatherRepository {
  MarineWeatherRepositoryImpl({
    required MarineWeatherDataSource dataSource,
    required this.ttl,
    Clock clock = systemClock,
  })  : _dataSource = dataSource,
        _clock = clock;

  final MarineWeatherDataSource _dataSource;
  final Duration ttl;
  final Clock _clock;

  static const _cellDegrees = 0.05;

  final _cache = <String, MarineConditions>{};
  final _inFlight = <String, Future<MarineConditions>>{};

  @override
  String get sourceName => _dataSource.name;

  static String _key(GeoPoint p) {
    String r(double v) =>
        ((v / _cellDegrees).round() * _cellDegrees).toStringAsFixed(2);
    return '${r(p.latitude)},${r(p.longitude)}';
  }

  MarineConditions? _fresh(String key) {
    final hit = _cache[key];
    if (hit == null) return null;
    return _clock().difference(hit.fetchedAt) < ttl ? hit : null;
  }

  @override
  Future<MarineConditions> conditionsAt(
    GeoPoint point, {
    bool forceRefresh = false,
  }) {
    final key = _key(point);
    if (!forceRefresh) {
      final cached = _fresh(key);
      if (cached != null) return Future.value(cached);
    }
    return _inFlight[key] ??= _dataSource
        .fetch([point])
        .then((list) => _cache[key] = list.single)
        // Block body: returning the removed future would make whenComplete
        // wait on itself.
        .whenComplete(() {
          _inFlight.remove(key);
        });
  }

  @override
  Future<List<MarineConditions>> samplesAround(
    GeoPoint center,
    double radiusKm,
  ) async {
    final points = [
      for (final bearing in const [0.0, 90.0, 180.0, 270.0])
        Geo.destination(center, bearing, radiusKm),
    ];
    final missing = points.where((p) => _fresh(_key(p)) == null).toList();
    if (missing.isNotEmpty) {
      // One multi-coordinate request for all uncached points.
      final fetched = await _dataSource.fetch(missing);
      for (var i = 0; i < missing.length; i++) {
        _cache[_key(missing[i])] = fetched[i];
      }
    }
    return [for (final p in points) _cache[_key(p)]!];
  }
}
