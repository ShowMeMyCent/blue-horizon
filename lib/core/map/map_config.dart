/// Map rendering configuration (MapLibre). Every URL can be overridden with
/// `--dart-define`; a token for a keyed provider (e.g. MapTiler) is passed via
/// `BH_MAP_API_KEY` and substituted for `{key}` — it is never hardcoded.
///
/// Defaults are keyless public services, verified to respond:
/// - Base map: OpenFreeMap "positron" (OpenStreetMap / OpenMapTiles vector
///   tiles).
/// - Bathymetry: GEBCO WMS rendered per tile via MapLibre's
///   `{bbox-epsg-3857}` token. GEBCO's own colour ramp; global coverage.
/// - Nautical: OpenSeaMap seamark raster overlay (community data; coverage
///   in Indonesian waters is sparse).
class MapConfig {
  const MapConfig({
    this.enabled = true,
    this.styleUrl = defaultStyleUrl,
    this.bathymetryTileUrl = defaultBathymetryTileUrl,
    this.bathymetryAttribution = defaultBathymetryAttribution,
    this.seamarkTileUrl = defaultSeamarkTileUrl,
    this.seamarkAttribution = defaultSeamarkAttribution,
    this.labelFont = 'Noto Sans Regular',
    this.waterLayerId = 'water',
    this.firstLabelLayerId = 'waterway_line_label',
    this.styleBathymetryPattern = '',
    this.bathymetryVectorUrl = '',
    this.bathymetrySourceLayer = 'contour',
    this.bathymetryDepthField = 'depth',
    this.bathymetryShallowColor = '#008bf5',
    this.bathymetryDeepColor = '#000070',
    this.apiKey = '',
  });

  factory MapConfig.fromEnvironment() {
    const key = String.fromEnvironment('BH_MAP_API_KEY');
    String withKey(String url) => url.replaceAll('{key}', key);
    return MapConfig(
      enabled: const bool.fromEnvironment('BH_MAP_ENABLED', defaultValue: true),
      styleUrl: withKey(const String.fromEnvironment(
        'BH_MAP_STYLE_URL',
        defaultValue: defaultStyleUrl,
      )),
      bathymetryTileUrl: withKey(const String.fromEnvironment(
        'BH_BATHYMETRY_TILE_URL',
        defaultValue: defaultBathymetryTileUrl,
      )),
      bathymetryAttribution: const String.fromEnvironment(
        'BH_BATHYMETRY_ATTRIBUTION',
        defaultValue: defaultBathymetryAttribution,
      ),
      seamarkTileUrl: withKey(const String.fromEnvironment(
        'BH_SEAMARK_TILE_URL',
        defaultValue: defaultSeamarkTileUrl,
      )),
      seamarkAttribution: const String.fromEnvironment(
        'BH_SEAMARK_ATTRIBUTION',
        defaultValue: defaultSeamarkAttribution,
      ),
      labelFont: const String.fromEnvironment(
        'BH_MAP_LABEL_FONT',
        defaultValue: 'Noto Sans Regular',
      ),
      waterLayerId: const String.fromEnvironment(
        'BH_MAP_WATER_LAYER',
        defaultValue: 'water',
      ),
      firstLabelLayerId: const String.fromEnvironment(
        'BH_MAP_FIRST_LABEL_LAYER',
        defaultValue: 'waterway_line_label',
      ),
      styleBathymetryPattern: const String.fromEnvironment(
        'BH_MAP_BATHYMETRY_LAYERS',
      ),
      bathymetryVectorUrl: withKey(const String.fromEnvironment(
        'BH_BATHYMETRY_VECTOR_URL',
      )),
      bathymetrySourceLayer: const String.fromEnvironment(
        'BH_BATHYMETRY_SOURCE_LAYER',
        defaultValue: 'contour',
      ),
      bathymetryDepthField: const String.fromEnvironment(
        'BH_BATHYMETRY_DEPTH_FIELD',
        defaultValue: 'depth',
      ),
      bathymetryShallowColor: const String.fromEnvironment(
        'BH_BATHYMETRY_SHALLOW_COLOR',
        defaultValue: '#008bf5',
      ),
      bathymetryDeepColor: const String.fromEnvironment(
        'BH_BATHYMETRY_DEEP_COLOR',
        defaultValue: '#000070',
      ),
      apiKey: key,
    );
  }

  static const defaultStyleUrl =
      'https://tiles.openfreemap.org/styles/positron';
  static const defaultBathymetryTileUrl = 'https://wms.gebco.net/mapserv'
      '?service=WMS&request=GetMap&version=1.3.0&layers=GEBCO_LATEST'
      '&styles=&crs=EPSG:3857&bbox={bbox-epsg-3857}'
      '&width=256&height=256&format=image/png';
  static const defaultBathymetryAttribution =
      'Bathymetry © GEBCO Compilation Group — not for navigation';
  static const defaultSeamarkTileUrl =
      'https://tiles.openseamap.org/seamark/{z}/{x}/{y}.png';
  static const defaultSeamarkAttribution =
      'Seamarks © OpenSeaMap contributors — not a navigation chart';

  /// `false` renders a placeholder instead of a map (e.g. widget tests,
  /// devices without GL support).
  final bool enabled;
  final String styleUrl;

  /// Raster tile URL template; empty disables the bathymetry layer.
  final String bathymetryTileUrl;
  final String bathymetryAttribution;

  /// Raster tile URL template; empty disables the nautical layer.
  final String seamarkTileUrl;
  final String seamarkAttribution;

  /// Must exist in the style's glyph server (OpenFreeMap: Noto Sans).
  final String labelFont;

  /// Style layer recoloured so sea and land are clearly distinct; skipped if
  /// the style has no such layer.
  final String waterLayerId;

  /// Bathymetry is inserted below this style layer so place names stay
  /// readable; appended on top of the base map if it does not exist.
  final String firstLabelLayerId;

  /// Regular expression selecting bathymetry layers that the base style
  /// already contains (e.g. MapTiler Ocean's depth bands, contours and
  /// seafloor relief). When set, the bathymetry toggle shows/hides those
  /// layers instead of adding a raster overlay.
  final String styleBathymetryPattern;

  /// Vector tile source (TileJSON URL) with depth polygons, e.g.
  /// `https://api.maptiler.com/tiles/ocean/tiles.json?key={key}`. Styled as
  /// stepped depth bands by `BathymetryStyle`.
  final String bathymetryVectorUrl;
  final String bathymetrySourceLayer;
  final String bathymetryDepthField;
  final String bathymetryShallowColor;
  final String bathymetryDeepColor;
  final String apiKey;

  bool get styleProvidesBathymetry => styleBathymetryPattern.isNotEmpty;

  bool get hasVectorBathymetry =>
      !styleProvidesBathymetry && bathymetryVectorUrl.isNotEmpty;

  bool get hasRasterBathymetry =>
      !styleProvidesBathymetry &&
      !hasVectorBathymetry &&
      bathymetryTileUrl.isNotEmpty;

  bool get hasBathymetry =>
      styleProvidesBathymetry || hasVectorBathymetry || hasRasterBathymetry;

  /// Real vector depth data is available (shown by default).
  bool get hasDepthBands => styleProvidesBathymetry || hasVectorBathymetry;

  bool get hasSeamarks => seamarkTileUrl.isNotEmpty;
}
