import 'package:flutter/material.dart';

class MapProviderOption {
  final String id;
  final String name;
  final String subtitle;
  final bool requiresApiKey;
  final double minZoom;
  final double maxZoom;
  final int maxNativeZoom;
  final String attribution;

  const MapProviderOption({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.requiresApiKey,
    this.minZoom = 3.0,
    this.maxZoom = 19.0,
    this.maxNativeZoom = 19,
    this.attribution = '© OpenStreetMap contributors',
  });
}

class MapColorOption {
  final String id;
  final String name;
  final Color previewColor;
  final Color? darkBg;
  final Color? darkFg;
  final Color? lightTint;

  const MapColorOption({
    required this.id,
    required this.name,
    required this.previewColor,
    this.darkBg,
    this.darkFg,
    this.lightTint,
  });
}

class MapTileConfig {
  static const double defaultMinZoom = 3.0;

  static const List<MapProviderOption> providers = [
    MapProviderOption(
      id: 'osm_standard',
      name: 'OpenStreetMap',
      subtitle: 'Free • No API key required',
      requiresApiKey: false,
      minZoom: 3.0,
      maxZoom: 19.0,
      maxNativeZoom: 19,
      attribution: '© OpenStreetMap contributors',
    ),
    MapProviderOption(
      id: 'osm_hot',
      name: 'OSM Humanitarian',
      subtitle: 'Free • Clean street style, no key',
      requiresApiKey: false,
      minZoom: 3.0,
      maxZoom: 19.0,
      maxNativeZoom: 19,
      attribution: '© OpenStreetMap contributors · HOT',
    ),
    MapProviderOption(
      id: 'opentopomap',
      name: 'OpenTopoMap',
      subtitle: 'Free • Terrain & trails (max zoom 17)',
      requiresApiKey: false,
      minZoom: 3.0,
      maxZoom: 17.0,
      maxNativeZoom: 17,
      attribution: '© OpenTopoMap (CC-BY-SA) · © OpenStreetMap',
    ),
    MapProviderOption(
      id: 'carto',
      name: 'Carto Basemaps',
      subtitle: 'Requires your Carto API key',
      requiresApiKey: true,
      minZoom: 3.0,
      maxZoom: 19.0,
      maxNativeZoom: 19,
      attribution: '© CARTO · © OpenStreetMap contributors',
    ),
  ];

  static const List<MapColorOption> colorOptions = [
    MapColorOption(
      id: 'auto',
      name: 'Auto',
      previewColor: Color(0xFF8E8E93),
    ),
    MapColorOption(
      id: 'midnight',
      name: 'Midnight',
      previewColor: Color(0xFF141418),
      darkBg: Color(0xFF050507),
      darkFg: Color(0xFFE0E0E8),
      lightTint: Color(0xFFD8DAE0),
    ),
    MapColorOption(
      id: 'ocean',
      name: 'Ocean',
      previewColor: Color(0xFF0A4DA2),
      darkBg: Color(0xFF061126),
      darkFg: Color(0xFFAAD2FF),
      lightTint: Color(0xFF60A5FA),
    ),
    MapColorOption(
      id: 'emerald',
      name: 'Emerald',
      previewColor: Color(0xFF0E6B47),
      darkBg: Color(0xFF061912),
      darkFg: Color(0xFFA2F0C8),
      lightTint: Color(0xFF34D399),
    ),
    MapColorOption(
      id: 'crimson',
      name: 'Crimson',
      previewColor: Color(0xFF9F1239),
      darkBg: Color(0xFF19060E),
      darkFg: Color(0xFFFFB8CC),
      lightTint: Color(0xFFFB7185),
    ),
    MapColorOption(
      id: 'amber',
      name: 'Sepia',
      previewColor: Color(0xFFB45309),
      darkBg: Color(0xFF1A1205),
      darkFg: Color(0xFFFDE68A),
      lightTint: Color(0xFFF59E0B),
    ),
    MapColorOption(
      id: 'natural',
      name: 'Daylight',
      previewColor: Color(0xFF60B669),
    ),
  ];

  static MapProviderOption getOption(String id) {
    return providers.firstWhere(
      (p) => p.id == id,
      orElse: () => providers.first,
    );
  }

  static double clampZoom(String providerId, double zoom) {
    final option = getOption(providerId);
    return zoom.clamp(option.minZoom, option.maxZoom).toDouble();
  }

  static MapColorOption getColorOption(String id) {
    return colorOptions.firstWhere(
      (c) => c.id == id,
      orElse: () => colorOptions.first,
    );
  }

  static String buildTileUrl({
    required String providerId,
    required bool isDark,
    required String cartoApiKey,
    String mapColorId = 'auto',
  }) {
    switch (providerId) {
      case 'osm_hot':
        return 'https://{s}.tile.openstreetmap.fr/hot/{z}/{x}/{y}.png';
      case 'opentopomap':
        return 'https://tile.opentopomap.org/{z}/{x}/{y}.png';
      case 'carto':
        final bool useCartoDark = mapColorId == 'auto' ? isDark : mapColorId != 'natural';
        final style = useCartoDark ? 'dark_all' : 'light_all';
        final trimmed = cartoApiKey.trim();
        if (trimmed.isNotEmpty) {
          return 'https://basemaps.cartocdn.com/$style/{z}/{x}/{y}@2x.png?api_key=${Uri.encodeQueryComponent(trimmed)}';
        }
        return 'https://basemaps.cartocdn.com/$style/{z}/{x}/{y}@2x.png';
      case 'osm_standard':
      default:
        return 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
    }
  }

  static List<String> getSubdomains(String providerId) {
    if (providerId == 'osm_hot') {
      return const ['a', 'b', 'c'];
    }
    return const [];
  }

  /// Explicit compliant User-Agent (mutable map copy required by flutter_map).
  static Map<String, String> buildHeaders() => <String, String>{
        'User-Agent': 'MyWorkoutsApp/1.0 (com.chathushka.workouts)',
      };

  static const ColorFilter _defaultDarkFilter = ColorFilter.matrix(<double>[
    -0.174, -0.586, -0.059, 0.0, 222,
    -0.174, -0.586, -0.059, 0.0, 224,
    -0.174, -0.586, -0.059, 0.0, 229,
     0.000,  0.000,  0.000, 1.0,   0,
  ]);
  static final Map<String, ColorFilter?> _presetFilterCache = <String, ColorFilter?>{};

  static String redactApiKey(String text) {
    return text.replaceAll(RegExp(r'(api_key=)[^&\s]+', caseSensitive: false), r'$1[REDACTED]');
  }

  static ColorFilter? resolveColorFilter({
    required String providerId,
    required bool isDark,
    required String mapColorId,
    required int customColorValue,
  }) {
    if (mapColorId == 'natural') {
      return null;
    }

    if (mapColorId == 'auto') {
      if (isDark && providerId != 'carto') {
        return _defaultDarkFilter;
      }
      return null;
    }

    if (mapColorId == 'custom') {
      final Color picked = Color(customColorValue);
      final HSLColor hsl = HSLColor.fromColor(picked);
      if (isDark) {
        final Color bg = hsl
            .withSaturation(hsl.saturation.clamp(0.42, 0.90))
            .withLightness(0.08)
            .toColor();
        final Color fg = hsl
            .withSaturation(hsl.saturation.clamp(0.35, 0.85))
            .withLightness(0.78)
            .toColor();
        return _invertedTintMatrix(bg: bg, fg: fg, isCartoDark: providerId == 'carto');
      } else {
        final Color tint = hsl
            .withSaturation(hsl.saturation.clamp(0.40, 0.92))
            .withLightness(0.50)
            .toColor();
        return _lightTintMatrix(tint: tint);
      }
    }

    final bool isCartoDark = providerId == 'carto';
    final String cacheKey = '$mapColorId|$isDark|$isCartoDark';
    if (_presetFilterCache.containsKey(cacheKey)) {
      return _presetFilterCache[cacheKey];
    }

    final option = getColorOption(mapColorId);
    ColorFilter? resolved;
    if (isDark) {
      if (option.darkBg != null && option.darkFg != null) {
        resolved = _invertedTintMatrix(
          bg: option.darkBg!,
          fg: option.darkFg!,
          isCartoDark: isCartoDark,
        );
      } else {
        resolved = isCartoDark ? null : _defaultDarkFilter;
      }
    } else if (option.lightTint != null) {
      resolved = _lightTintMatrix(tint: option.lightTint!);
    }

    _presetFilterCache[cacheKey] = resolved;
    return resolved;
  }

  /// Maps raster tiles cleanly onto `(fg -> dark lines)` and `(bg -> land/blocks)`.
  /// For Carto `dark_all` tiles (already dark), maps luminance monotonically without inversion.
  static ColorFilter _invertedTintMatrix({
    required Color bg,
    required Color fg,
    required bool isCartoDark,
  }) {
    final double bgR = bg.r * 255.0;
    final double bgG = bg.g * 255.0;
    final double bgB = bg.b * 255.0;
    final double fgR = fg.r * 255.0;
    final double fgG = fg.g * 255.0;
    final double fgB = fg.b * 255.0;

    // Matrix multipliers must be in [0..1] because Skia inputs RGB are [0..255],
    // while column 4 (offset) is in [0..255].
    final double dR = fg.r - bg.r;
    final double dG = fg.g - bg.g;
    final double dB = fg.b - bg.b;

    if (isCartoDark) {
      // L=0 stays dark (bg), L=1 maps to bright roads (fg)
      return ColorFilter.matrix(<double>[
        dR * 0.2126, dR * 0.7152, dR * 0.0722, 0.0, bgR,
        dG * 0.2126, dG * 0.7152, dG * 0.0722, 0.0, bgG,
        dB * 0.2126, dB * 0.7152, dB * 0.0722, 0.0, bgB,
        0.0, 0.0, 0.0, 1.0, 0.0,
      ]);
    }

    // Standard light tiles inverted: L=1 (land) -> bg, L=0 (streets/lines) -> fg
    return ColorFilter.matrix(<double>[
      -dR * 0.2126, -dR * 0.7152, -dR * 0.0722, 0.0, fgR,
      -dG * 0.2126, -dG * 0.7152, -dG * 0.0722, 0.0, fgG,
      -dB * 0.2126, -dB * 0.7152, -dB * 0.0722, 0.0, fgB,
      0.0, 0.0, 0.0, 1.0, 0.0,
    ]);
  }

  /// Tints bright daylight map tiles softly while keeping street contrast crisp.
  static ColorFilter _lightTintMatrix({required Color tint}) {
    final double tr = tint.r;
    final double tg = tint.g;
    final double tb = tint.b;
    const double base = 0.56;
    const double mix = 0.44;
    return ColorFilter.matrix(<double>[
      base + mix * 0.2126 * tr, mix * 0.7152 * tr, mix * 0.0722 * tr, 0.0, 0.0,
      mix * 0.2126 * tg, base + mix * 0.7152 * tg, mix * 0.0722 * tg, 0.0, 0.0,
      mix * 0.2126 * tb, mix * 0.7152 * tb, base + mix * 0.0722 * tb, 0.0, 0.0,
      0.0, 0.0, 0.0, 1.0, 0.0,
    ]);
  }
}
