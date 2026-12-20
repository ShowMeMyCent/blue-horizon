import '../../../core/utils/geo.dart';
import '../domain/marine_conditions.dart';

/// A marine forecast provider. Implementations must report missing
/// variables as [Measurement.missing] rather than inventing values.
///
/// Open-Meteo is the implemented provider. A BMKG provider can be added
/// behind this interface once a coordinate-based BMKG marine endpoint and
/// its access terms are available to the project.
abstract class MarineWeatherDataSource {
  String get name;

  /// One result per input point, in the same order. Throws
  /// [MarineWeatherException] when nothing could be retrieved.
  Future<List<MarineConditions>> fetch(List<GeoPoint> points);
}
