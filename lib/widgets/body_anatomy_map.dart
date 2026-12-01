import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

enum BodySex { male, female }

enum BodyViewSide { front, back }

/// Anatomical muscle region paired with tap hit-test paths and Body Measurement aliases.
class BodyMuscleZone {
  final String id;
  final String displayName;
  final String subtitle;
  final String defaultCategory;
  final List<String> aliases;
  final bool isSecondary;
  final List<Path> fillPaths;
  final List<Path> detailStrokes;

  const BodyMuscleZone({
    required this.id,
    required this.displayName,
    required this.subtitle,
    required this.defaultCategory,
    required this.aliases,
    this.isSecondary = false,
    required this.fillPaths,
    this.detailStrokes = const [],
  });
}

class _BodyGeometry {
  final Path silhouette;
  final List<BodyMuscleZone> zones;

  const _BodyGeometry({
    required this.silhouette,
    required this.zones,
  });
}

/// Interactive anatomical body widget matching the exact silhouette, proportions,
/// and muscle anatomy of the reference diagrams across any screen size.
class BodyAnatomyMap extends StatefulWidget {
  final BodySex sex;
  final BodyViewSide side;
  final String? selectedMuscleId;
  final Set<String> measuredMuscleIds;
  final Color? highlightColor;
  final bool isDarkSurface;
  final ValueChanged<BodyMuscleZone> onMuscleSelected;

  const BodyAnatomyMap({
    super.key,
    required this.sex,
    required this.side,
    required this.selectedMuscleId,
    this.measuredMuscleIds = const {},
    this.highlightColor,
    this.isDarkSurface = true,
    required this.onMuscleSelected,
  });

  static const double _vbWidth = 768.0;
  static const double _vbHeight = 1024.0;

  @override
  State<BodyAnatomyMap> createState() => _BodyAnatomyMapState();
}

class _BodyAnatomyMapState extends State<BodyAnatomyMap>
    with SingleTickerProviderStateMixin {
  late final AnimationController _tapController;
  Offset? _rippleNormPoint;

  @override
  void initState() {
    super.initState();
    _tapController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
  }

  @override
  void didUpdateWidget(covariant BodyAnatomyMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sex != widget.sex || oldWidget.side != widget.side) {
      _rippleNormPoint = null;
      _tapController.reset();
    }
  }

  @override
  void dispose() {
    _tapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final _BodyGeometry geometry = _BodyGeometryCache.get(widget.sex, widget.side);
    final Color activeColor = widget.highlightColor ?? const Color(0xFFEB5344);

    return AspectRatio(
      aspectRatio: BodyAnatomyMap._vbWidth / BodyAnatomyMap._vbHeight,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final double w = constraints.maxWidth;
          final double h = constraints.maxHeight;
          final double scale = math.min(
            w / BodyAnatomyMap._vbWidth,
            h / BodyAnatomyMap._vbHeight,
          );
          final double dx = (w - BodyAnatomyMap._vbWidth * scale) / 2.0;
          final double dy = (h - BodyAnatomyMap._vbHeight * scale) / 2.0;

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (details) {
              final Offset local = details.localPosition;
              final Offset norm = Offset(
                (local.dx - dx) / scale,
                (local.dy - dy) / scale,
              );
              final BodyMuscleZone? hit = _hitTest(geometry, norm);
              if (hit != null) {
                HapticFeedback.selectionClick();
                _rippleNormPoint = norm;
                _tapController.forward(from: 0.0);
                widget.onMuscleSelected(hit);
              }
            },
            child: AnimatedBuilder(
              animation: _tapController,
              builder: (context, child) {
                final double t = _tapController.value;
                double flexScale = 1.0;
                if (_tapController.isAnimating && t > 0.0 && t < 1.0) {
                  // Crisp 1.0 -> 0.985 -> 1.012 -> 1.0 flex wave on muscle selection
                  flexScale = 1.0 - math.sin(t * math.pi * 2.0) * (1.0 - t) * 0.014;
                }
                return Transform.scale(
                  scale: flexScale,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      child!,
                      if (_rippleNormPoint != null && t > 0.0 && t < 1.0)
                        IgnorePointer(
                          child: CustomPaint(
                            painter: _MuscleTapRipplePainter(
                              center: Offset(
                                dx + _rippleNormPoint!.dx * scale,
                                dy + _rippleNormPoint!.dy * scale,
                              ),
                              progress: t,
                              color: activeColor,
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
              child: RepaintBoundary(
                child: CustomPaint(
                  size: Size(w, h),
                  isComplex: true,
                  willChange: false,
                  painter: _BodyAnatomyPainter(
                    geometry: geometry,
                    cacheKey:
                        '${widget.sex.name}_${widget.side.name}_${widget.isDarkSurface ? "d" : "l"}',
                    selectedMuscleId: widget.selectedMuscleId,
                    measuredMuscleIds: widget.measuredMuscleIds,
                    activeColor: activeColor,
                    isDarkSurface: widget.isDarkSurface,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  BodyMuscleZone? _hitTest(_BodyGeometry geometry, Offset point) {
    // 1. Direct path hit
    for (final zone in geometry.zones) {
      for (final path in zone.fillPaths) {
        if (path.contains(point)) return zone;
      }
    }
    // 2. Generous 18px tolerance inside 768x1024 space for slender muscles/calves/neck
    BodyMuscleZone? nearest;
    double bestDist2 = 18.0 * 18.0;
    for (final zone in geometry.zones) {
      for (final path in zone.fillPaths) {
        final Rect b = path.getBounds();
        final double cx = point.dx.clamp(b.left, b.right);
        final double cy = point.dy.clamp(b.top, b.bottom);
        final double d2 = (point.dx - cx) * (point.dx - cx) + (point.dy - cy) * (point.dy - cy);
        if (d2 < bestDist2) {
          bestDist2 = d2;
          nearest = zone;
        }
      }
    }
    return nearest;
  }
}

class _MuscleTapRipplePainter extends CustomPainter {
  final Offset center;
  final double progress;
  final Color color;

  const _MuscleTapRipplePainter({
    required this.center,
    required this.progress,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double eased = Curves.easeOutCubic.transform(progress);
    final double alpha = ((1.0 - progress) * 0.60).clamp(0.0, 1.0);
    final double radius = 8.0 + eased * 28.0;

    final Paint ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4 * (1.0 - eased * 0.55)
      ..color = color.withValues(alpha: alpha);
    canvas.drawCircle(center, radius, ringPaint);

    if (progress < 0.55) {
      final Paint fillPaint = Paint()
        ..style = PaintingStyle.fill
        ..color = color.withValues(alpha: ((0.55 - progress) * 0.35).clamp(0.0, 1.0));
      canvas.drawCircle(center, radius * 0.72, fillPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _MuscleTapRipplePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.center != center ||
      oldDelegate.color != color;
}

class BodyAnatomyLookup {
  static List<BodyMuscleZone> zonesFor(BodySex sex, BodyViewSide side) {
    return _BodyGeometryCache.get(sex, side).zones;
  }

  static BodyMuscleZone findZone(BodySex sex, BodyViewSide side, String? id) {
    final zones = zonesFor(sex, side);
    if (id != null) {
      for (final z in zones) {
        if (z.id == id) return z;
      }
    }
    return zones.firstWhere(
      (z) => z.id == (side == BodyViewSide.front ? 'chest' : 'lats'),
      orElse: () => zones.first,
    );
  }
}

class _BodyAnatomyPainter extends CustomPainter {
  final _BodyGeometry geometry;
  final String cacheKey;
  final String? selectedMuscleId;
  final Set<String> measuredMuscleIds;
  final Color activeColor;
  final bool isDarkSurface;

  const _BodyAnatomyPainter({
    required this.geometry,
    required this.cacheKey,
    required this.selectedMuscleId,
    required this.measuredMuscleIds,
    required this.activeColor,
    required this.isDarkSurface,
  });

  // Bounded LRU cache of pre-recorded static vector Picture layers (halo + silhouette + cream muscles).
  // Eliminates re-tessellating 60+ cubic paths on every muscle tap and avoids GPU blur layer churn.
  static final Map<String, ui.Picture> _baseLayerCache = <String, ui.Picture>{};

  static final Paint _darkHaloOuter = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 9.0
    ..strokeJoin = StrokeJoin.round
    ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.06);
  static final Paint _darkHaloMid = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 5.0
    ..strokeJoin = StrokeJoin.round
    ..color = const Color(0xFFEAEAEB).withValues(alpha: 0.16);
  static final Paint _darkHaloInner = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.0
    ..strokeJoin = StrokeJoin.round
    ..color = const Color(0xFFF4F4F5).withValues(alpha: 0.56);
  static final Paint _lightHaloOuter = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 5.5
    ..strokeJoin = StrokeJoin.round
    ..color = const Color(0xFF000000).withValues(alpha: 0.08);
  static final Paint _lightSilhouetteEdge = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.8
    ..strokeJoin = StrokeJoin.round
    ..color = const Color(0xFF232329);

  static final Paint _darkSilhouetteFill = Paint()
    ..style = PaintingStyle.fill
    ..color = const Color(0xFF070709);
  static final Paint _lightSilhouetteFill = Paint()
    ..style = PaintingStyle.fill
    ..color = const Color(0xFF141418);

  static final Paint _darkCreamFill = Paint()
    ..style = PaintingStyle.fill
    ..color = const Color(0xFFF3F0EE);
  static final Paint _lightCreamFill = Paint()
    ..style = PaintingStyle.fill
    ..color = const Color(0xFFF5F2F0);
  static final Paint _darkMuscleEdge = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.9
    ..strokeJoin = StrokeJoin.round
    ..color = const Color(0x80000000);
  static final Paint _lightMuscleEdge = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.0
    ..strokeJoin = StrokeJoin.round
    ..color = const Color(0xB8000000);
  static final Paint _activeInkEdge = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.15
    ..strokeJoin = StrokeJoin.round
    ..color = const Color(0x73000000);

  ui.Picture _getOrRecordBaseLayer() {
    final ui.Picture? cached = _baseLayerCache[cacheKey];
    if (cached != null) return cached;

    // Keep cache bounded to 4 views max so memory stays tiny and deterministic.
    if (_baseLayerCache.length >= 4) {
      final String oldestKey = _baseLayerCache.keys.first;
      _baseLayerCache.remove(oldestKey)?.dispose();
    }

    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas c = Canvas(
      recorder,
      const Rect.fromLTWH(-12, -12, BodyAnatomyMap._vbWidth + 24, BodyAnatomyMap._vbHeight + 24),
    );

    if (isDarkSurface) {
      c.drawPath(geometry.silhouette, _darkHaloOuter);
      c.drawPath(geometry.silhouette, _darkHaloMid);
      c.drawPath(geometry.silhouette, _darkHaloInner);
      c.drawPath(geometry.silhouette, _darkSilhouetteFill);
    } else {
      c.drawPath(geometry.silhouette, _lightHaloOuter);
      c.drawPath(geometry.silhouette, _lightSilhouetteFill);
      c.drawPath(geometry.silhouette, _lightSilhouetteEdge);
    }

    final Paint fill = isDarkSurface ? _darkCreamFill : _lightCreamFill;
    final Paint edge = isDarkSurface ? _darkMuscleEdge : _lightMuscleEdge;
    for (final zone in geometry.zones) {
      for (final path in zone.fillPaths) {
        c.drawPath(path, fill);
        c.drawPath(path, edge);
      }
    }

    final ui.Picture pic = recorder.endRecording();
    _baseLayerCache[cacheKey] = pic;
    return pic;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final double scale = math.min(
      size.width / BodyAnatomyMap._vbWidth,
      size.height / BodyAnatomyMap._vbHeight,
    );
    final double dx = (size.width - BodyAnatomyMap._vbWidth * scale) / 2.0;
    final double dy = (size.height - BodyAnatomyMap._vbHeight * scale) / 2.0;

    canvas.save();
    canvas.translate(dx, dy);
    canvas.scale(scale);

    // 1. Single GPU command list draw for silhouette, glow, and all cream muscle bellies.
    canvas.drawPicture(_getOrRecordBaseLayer());

    // 2. Highlight ring on measured (non-selected) zones, plus active highlight fill.
    final Paint measuredRingPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.65
      ..strokeJoin = StrokeJoin.round
      ..color = activeColor.withValues(alpha: 0.55);

    BodyMuscleZone? selectedZone;
    for (final zone in geometry.zones) {
      if (zone.id == selectedMuscleId) {
        selectedZone = zone;
        continue;
      }
      if (measuredMuscleIds.contains(zone.id)) {
        for (final path in zone.fillPaths) {
          canvas.drawPath(path, measuredRingPaint);
        }
      }
    }

    if (selectedZone != null) {
      final Paint activeHaloPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.2
        ..strokeJoin = StrokeJoin.round
        ..color = activeColor.withValues(alpha: 0.30);
      final Paint selectedFillPaint = Paint()
        ..style = PaintingStyle.fill
        ..color = activeColor;
      for (final path in selectedZone.fillPaths) {
        canvas.drawPath(path, activeHaloPaint);
        canvas.drawPath(path, selectedFillPaint);
        canvas.drawPath(path, _activeInkEdge);
      }
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BodyAnatomyPainter oldDelegate) {
    return oldDelegate.geometry != geometry ||
        oldDelegate.selectedMuscleId != selectedMuscleId ||
        oldDelegate.activeColor != activeColor ||
        oldDelegate.isDarkSurface != isDarkSurface ||
        !_setsEqual(oldDelegate.measuredMuscleIds, measuredMuscleIds);
  }

  bool _setsEqual(Set<String> a, Set<String> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (final v in a) {
      if (!b.contains(v)) return false;
    }
    return true;
  }
}

class _BodyGeometryCache {
  static final Map<String, _BodyGeometry> _cache = {};

  static _BodyGeometry get(BodySex sex, BodyViewSide side) {
    final key = '${sex.name}_${side.name}';
    return _cache.putIfAbsent(key, () => _build(sex, side));
  }

  static Path _buildPolyPath(List<double> coords, double curveFactor) {
    final int n = coords.length ~/ 2;
    final path = Path();
    if (n < 3) return path;
    if (curveFactor <= 0.001) {
      path.moveTo(coords[0], coords[1]);
      for (int i = 1; i < n; i++) {
        path.lineTo(coords[i * 2], coords[i * 2 + 1]);
      }
      path.close();
      return path;
    }

    path.moveTo(coords[0], coords[1]);
    for (int i = 0; i < n; i++) {
      final int prev = (i - 1 + n) % n;
      final int curr = i;
      final int next = (i + 1) % n;
      final int next2 = (i + 2) % n;

      final double px = coords[prev * 2];
      final double py = coords[prev * 2 + 1];
      final double cx = coords[curr * 2];
      final double cy = coords[curr * 2 + 1];
      final double nx = coords[next * 2];
      final double ny = coords[next * 2 + 1];
      final double n2x = coords[next2 * 2];
      final double n2y = coords[next2 * 2 + 1];

      final double cp1x = cx + (nx - px) * curveFactor;
      final double cp1y = cy + (ny - py) * curveFactor;
      final double cp2x = nx - (n2x - cx) * curveFactor;
      final double cp2y = ny - (n2y - cy) * curveFactor;

      path.cubicTo(cp1x, cp1y, cp2x, cp2y, nx, ny);
    }
    path.close();
    return path;
  }

  static _BodyGeometry _build(BodySex sex, BodyViewSide side) {
    switch ((sex, side)) {
      case (BodySex.male, BodyViewSide.front):
        return _buildMaleFront();
      case (BodySex.male, BodyViewSide.back):
        return _buildMaleBack();
      case (BodySex.female, BodyViewSide.front):
        return _buildFemaleFront();
      case (BodySex.female, BodyViewSide.back):
        return _buildFemaleBack();
    }
  }

  static _BodyGeometry _buildMaleFront() {
    final Path silhouette = _buildPolyPath(const <double>[378,18,389,19,402,25,410,26,414,30,417,39,422,41,426,53,430,56,428,81,431,83,431,92,426,103,426,107,424,110,419,111,417,120,417,137,420,144,432,153,464,171,481,171,491,173,502,178,508,182,520,196,526,210,528,222,525,251,535,266,542,281,545,300,544,315,546,321,552,331,565,346,573,362,577,383,578,405,587,433,593,445,611,451,621,460,640,471,639,476,634,479,623,479,622,487,626,491,631,501,640,511,641,518,638,521,627,521,627,531,625,534,620,535,618,533,610,533,609,536,605,539,600,538,595,530,581,532,577,527,571,499,562,479,560,455,544,431,514,400,514,398,506,389,499,372,494,337,485,325,478,311,476,303,468,303,464,313,462,314,453,331,450,342,450,363,471,418,476,450,483,471,490,503,493,531,493,549,488,587,481,611,472,630,467,648,467,674,484,724,486,752,483,769,471,802,464,832,459,869,458,903,463,919,464,938,475,955,486,966,498,972,503,978,503,983,496,988,489,988,486,990,472,992,461,992,455,995,439,994,436,991,425,987,419,977,419,964,421,960,421,931,419,929,418,920,422,910,424,897,423,850,416,808,405,783,400,761,401,736,411,702,412,682,397,632,394,589,391,572,389,569,388,554,380,554,377,577,374,587,370,636,356,682,356,697,365,727,368,745,368,757,364,779,354,801,350,816,344,859,344,899,350,921,347,931,347,961,349,967,348,980,341,988,333,990,331,993,325,995,313,995,307,992,296,992,282,990,279,988,272,988,265,982,265,978,270,972,279,968,292,956,299,946,301,940,305,936,304,922,309,910,310,901,309,870,304,832,296,799,287,777,282,750,282,737,285,719,301,674,301,648,296,630,288,614,282,595,275,551,277,508,285,470,292,449,296,421,300,407,318,364,318,344,316,335,300,304,292,303,283,325,274,337,270,368,261,391,252,401,252,403,228,426,207,458,208,468,206,479,196,503,190,529,187,532,173,530,170,537,163,539,160,537,159,532,152,532,148,535,144,534,141,529,142,521,131,521,127,517,127,513,130,511,132,506,135,504,145,489,145,479,132,478,128,473,129,470,147,460,157,451,174,446,183,429,190,405,192,374,197,357,207,340,215,332,222,321,223,298,226,281,232,268,242,253,240,223,243,207,248,196,252,190,264,179,276,173,285,171,306,170,307,168,310,168,311,166,339,151,349,143,351,134,351,121,349,111,346,111,343,108,337,91,337,83,340,81,340,70,337,57,340,53,342,53,349,35,352,34,356,28,362,27], 0.08);
    return _BodyGeometry(
      silhouette: silhouette,
      zones: [
        BodyMuscleZone(
          id: 'neck',
          displayName: 'Neck',
          subtitle: 'Sternocleidomastoid & Traps Collar',
          defaultCategory: 'Neck',
          aliases: const ['neck', 'traps'],
          isSecondary: true,
          fillPaths: [
            _buildPolyPath(const <double>[351,149,352,149,352,154,351,154,351,160,350,160,349,167,348,167,347,171,345,172,345,174,340,179,335,179,335,178,317,173,322,168,324,168,325,166,327,166,328,164,330,164,334,160,340,158,341,156,346,154], 0.115),
            _buildPolyPath(const <double>[358,131,365,138,365,140,367,141,367,143,370,147,370,150,371,150,371,153,372,153,372,156,374,159,375,167,376,167,380,191,376,188,376,186,372,182,372,180,368,174,368,171,366,169,366,166,364,164,364,160,362,157,360,144,359,144], 0.115),
            _buildPolyPath(const <double>[410,130,411,130,411,132,410,132,408,149,407,149,407,153,406,153,406,157,405,157,402,169,400,171,400,174,399,174,396,182,394,183,392,188,388,191,391,171,392,171,392,167,393,167,393,163,394,163,394,159,395,159,397,150,399,148,400,143,402,142,404,137,409,133], 0.115),
            _buildPolyPath(const <double>[416,149,418,151,420,151,422,154,424,154,425,156,427,156,428,158,432,159,436,163,443,166,450,173,439,176,439,177,435,177,432,179,427,178,420,169,420,166,419,166,419,163,417,160], 0.115),
            _buildPolyPath(const <double>[356,147,358,150,358,155,359,155,359,159,360,159,360,162,361,162,361,165,363,168,363,172,364,172,365,177,366,177,367,182,368,182,368,186,354,183,354,182,344,181,344,179,349,175,349,173,351,172,351,170,354,166,354,162,355,162,355,158,356,158], 0.115),
            _buildPolyPath(const <double>[411,147,412,147,412,158,413,158,414,166,415,166,417,172,419,173,419,175,424,179,424,181,399,186,401,179,402,179,402,176,404,174,409,156,410,156], 0.115),
          ],
        ),
        BodyMuscleZone(
          id: 'obliques',
          displayName: 'Hips & Obliques',
          subtitle: 'External Obliques & Serratus',
          defaultCategory: 'Hips',
          aliases: const ['hips', 'hip', 'obliques'],
          isSecondary: true,
          fillPaths: [
            _buildPolyPath(const <double>[314,284,317,286,323,287,331,292,331,295,332,295,332,298,334,301,335,311,328,308,321,301,321,299,319,298,319,296,316,292], 0.115),
            _buildPolyPath(const <double>[452,284,454,284,454,287,453,287,452,293,450,294,448,300,440,308,433,311,436,293,440,289,448,287], 0.115),
            _buildPolyPath(const <double>[316,309,324,311,334,321,334,323,338,329,338,332,339,332,343,362,340,360,340,358,337,356,337,354,334,352,333,348,331,347,331,345,330,345,330,343,325,335,323,327,320,323,320,320,318,318], 0.115),
            _buildPolyPath(const <double>[449,309,452,309,452,310,451,310,451,314,450,314,450,318,448,320,448,323,444,329,443,335,442,335,437,347,435,348,433,353,430,355,430,357,426,361,427,340,428,340,431,326,434,323,434,321,436,320,436,318,441,313,443,313,444,311,447,311], 0.115),
            _buildPolyPath(const <double>[328,350,329,350,330,354,332,355,332,357,334,358,334,360,336,361,336,363,338,364,339,369,341,371,341,375,342,375,344,404,345,404,345,417,344,418,342,418,342,417,336,415,334,412,332,412,326,406,326,404,324,403,324,401,321,397,321,394,320,394,320,382,321,382,321,378,322,378,323,372,324,372,326,364,327,364], 0.115),
            _buildPolyPath(const <double>[439,350,440,350,441,364,442,364,442,367,443,367,443,370,445,372,447,382,448,382,448,394,447,394,447,397,446,397,444,403,442,404,442,406,434,414,432,414,431,416,429,416,427,418,423,418,423,402,424,402,424,394,425,394,426,374,427,374,427,371,428,371,428,368,429,368,431,362,433,361,433,359,435,358,435,356,437,355], 0.115),
          ],
        ),
        BodyMuscleZone(
          id: 'shoulders',
          displayName: 'Shoulders',
          subtitle: 'Anterior & Lateral Deltoids',
          defaultCategory: 'Shoulders',
          aliases: const ['shoulders', 'shoulder', 'delts', 'deltoids'],
          fillPaths: [
            _buildPolyPath(const <double>[291,177,308,178,308,179,319,182,319,184,316,185,314,188,312,188,306,194,306,196,301,200,301,202,294,209,294,211,290,214,290,216,272,234,270,234,266,239,264,239,253,250,251,243,250,243,249,234,248,234,248,218,249,218,251,206,252,206,256,196,268,184,270,184,274,181,283,179,283,178,291,178], 0.115),
            _buildPolyPath(const <double>[469,177,484,178,484,179,494,181,494,182,498,183,499,185,501,185,503,188,505,188,509,192,509,194,512,196,512,198,514,199,516,206,517,206,517,209,518,209,519,216,520,216,520,233,519,233,519,238,518,238,518,242,517,242,515,250,505,240,503,240,499,235,497,235,478,216,478,214,474,211,474,209,471,207,471,205,468,203,468,201,464,198,464,196,456,188,454,188,452,185,449,184,450,182,452,182,454,180,461,179,461,178,469,178], 0.115),
          ],
        ),
        BodyMuscleZone(
          id: 'chest',
          displayName: 'Chest',
          subtitle: 'Pectoralis Major',
          defaultCategory: 'Chest',
          aliases: const ['chest', 'pec', 'pecs', 'bust'],
          fillPaths: [
            _buildPolyPath(const <double>[329,186,347,187,347,188,351,188,351,189,355,189,355,190,359,190,361,192,364,192,364,193,368,194,369,196,371,196,375,200,375,202,378,206,378,210,380,213,380,224,381,224,380,247,379,247,379,250,378,250,376,257,366,266,363,266,361,268,354,269,354,270,348,270,348,271,333,271,333,270,324,269,322,267,319,267,319,266,313,264,308,259,306,259,299,252,299,250,297,249,297,247,295,246,295,244,291,238,291,235,290,235,289,230,288,230,288,226,291,223,294,216,296,215,296,213,299,211,299,209,302,207,302,205,314,193,321,190,322,188,329,187], 0.115),
            _buildPolyPath(const <double>[427,186,439,186,439,187,445,188,445,189,451,191,452,193,454,193,467,206,467,208,470,210,470,212,472,213,472,215,474,216,474,218,476,219,476,221,480,225,480,230,479,230,478,236,476,238,476,241,474,242,474,244,471,247,471,249,469,250,469,252,462,259,460,259,458,262,456,262,455,264,453,264,449,267,440,269,440,270,435,270,435,271,420,271,420,270,414,270,414,269,410,269,410,268,407,268,405,266,402,266,392,257,390,250,389,250,389,247,388,247,388,215,389,215,390,206,391,206,393,200,402,193,405,193,407,191,417,189,417,188,427,187], 0.115),
          ],
        ),
        BodyMuscleZone(
          id: 'biceps',
          displayName: 'Biceps',
          subtitle: 'Biceps Brachii & Brachialis',
          defaultCategory: 'Biceps',
          aliases: const ['biceps', 'bicep', 'arm', 'arms'],
          fillPaths: [
            _buildPolyPath(const <double>[470,271,471,271,471,278,470,278,468,289,466,291,466,294,465,294,462,302,458,306,458,303,459,303,459,295,458,294,460,291,460,287,462,285,463,279], 0.115),
            _buildPolyPath(const <double>[244,265,245,265,245,268,244,268,244,271,242,274,242,279,240,282,238,299,237,299,237,310,236,310,237,336,236,336,236,332,235,332,234,324,233,324,233,320,232,320,232,314,231,314,231,292,232,292,232,288,233,288,234,282,236,280,236,277], 0.115),
            _buildPolyPath(const <double>[274,240,283,240,284,245,286,247,286,251,287,251,287,255,288,255,288,274,287,274,287,278,286,278,286,284,285,284,281,299,278,303,278,306,276,307,276,310,274,311,270,320,267,322,267,324,263,327,263,329,250,342,243,345,242,334,241,334,241,298,242,298,244,283,245,283,246,277,248,275,248,272,249,272,255,258,259,254,259,252,268,243,270,243], 0.115),
            _buildPolyPath(const <double>[297,271,300,273,300,275,302,276,302,278,304,279,304,281,307,285,307,288,309,291,310,308,309,308,308,304,306,303,306,300,304,299,304,296,301,292,299,281,298,281], 0.115),
            _buildPolyPath(const <double>[485,240,494,240,494,241,498,242,499,244,501,244,510,253,510,255,514,259,514,261,518,267,518,270,521,274,521,277,522,277,522,280,524,283,525,292,526,292,527,314,528,314,527,334,526,334,525,344,519,343,513,336,511,336,508,333,508,331,502,326,500,321,497,319,496,315,494,314,494,312,493,312,493,310,492,310,492,308,487,300,487,297,486,297,486,294,485,294,485,291,483,288,483,284,482,284,481,274,480,274,480,255,481,255,482,247,484,245], 0.115),
            _buildPolyPath(const <double>[523,265,526,267,526,269,530,273,530,275,534,281,534,284,536,287,536,292,537,292,537,314,536,314,536,320,535,320,532,336,531,336,531,326,532,326,531,299,530,299,528,282,526,279], 0.115),
            _buildPolyPath(const <double>[286,296,287,296,287,299,286,299,286,303,285,303,285,306,283,308,283,311,281,313,281,316,279,317,276,324,268,332,266,332,267,329,270,327,270,325,275,320,276,316,278,315,278,313,279,313,279,311,280,311,280,309,285,301], 0.115),
            _buildPolyPath(const <double>[481,296,484,300,484,303,485,303,490,315,492,316,493,320,495,321,495,323,498,325,498,327,501,329,502,332,500,332,492,324,489,317,487,316,487,313,486,313,484,306,483,306,483,303,482,303], 0.115),
          ],
        ),
        BodyMuscleZone(
          id: 'forearms',
          displayName: 'Forearm',
          subtitle: 'Brachioradialis & Flexors',
          defaultCategory: 'Forearm',
          aliases: const ['forearm', 'forearms', 'wrist'],
          fillPaths: [
            _buildPolyPath(const <double>[227,326,228,326,229,331,230,331,231,343,232,343,232,359,231,359,231,365,230,365,228,375,225,379,223,386,221,387,218,394,214,398,213,402,208,407,208,409,206,410,206,412,204,413,202,418,199,420,199,422,197,423,197,425,195,426,195,428,193,429,193,431,191,432,191,434,187,438,188,432,189,432,190,427,191,427,192,422,193,422,196,407,197,407,198,393,199,393,199,376,200,376,200,371,201,371,203,361,204,361,208,351,212,347,212,345,219,338,219,336,223,333,223,331,226,329], 0.115),
            _buildPolyPath(const <double>[540,326,542,327,544,332,548,335,548,337,552,340,552,342,556,345,556,347,560,351,560,353,565,361,567,371,568,371,568,377,569,377,569,394,570,394,571,407,572,407,572,411,573,411,573,415,574,415,577,427,580,431,580,434,581,434,583,440,581,439,581,437,579,436,577,431,574,429,572,424,569,422,569,420,567,419,567,417,565,416,563,411,560,409,560,407,558,406,558,404,556,403,556,401,554,400,554,398,550,394,548,388,546,387,546,385,543,382,543,379,540,375,538,365,537,365,537,360,536,360,536,341,537,341,537,335,538,335,538,331,539,331], 0.115),
            _buildPolyPath(const <double>[265,338,266,338,266,341,265,341,265,345,264,345,262,370,261,370,261,374,259,376,259,379,258,379,255,387,253,388,251,393,245,398,245,400,240,405,238,405,211,432,211,434,206,438,206,440,202,443,202,445,199,447,199,449,196,450,197,446,201,440,201,437,202,437,202,435,203,435,203,433,204,433,204,431,209,423,209,420,210,420,215,408,217,407,217,404,218,404,220,398,222,397,224,390,225,390,235,368,237,367,237,365,239,364,241,359,247,354,247,352,249,352,255,345,260,343], 0.115),
            _buildPolyPath(const <double>[502,339,506,340,508,343,510,343,512,346,514,346,516,349,518,349,523,354,523,356,527,359,527,361,530,363,530,365,532,366,532,368,533,368,533,370,534,370,534,372,535,372,535,374,536,374,536,376,537,376,537,378,538,378,538,380,539,380,539,382,540,382,540,384,541,384,541,386,542,386,542,388,543,388,543,390,544,390,544,392,545,392,545,394,546,394,546,396,547,396,547,398,548,398,548,400,549,400,549,402,550,402,550,404,551,404,551,406,552,406,552,408,553,408,553,410,554,410,554,412,555,412,555,414,556,414,556,416,557,416,557,418,558,418,558,420,559,420,559,422,560,422,560,424,561,424,561,426,566,434,566,437,570,443,572,450,560,438,560,436,555,432,555,430,532,407,530,407,530,405,528,405,528,403,518,394,518,392,516,391,516,389,512,385,512,383,509,379,508,373,507,373,507,369,506,369,504,345,503,345], 0.115),
          ],
        ),
        BodyMuscleZone(
          id: 'abs',
          displayName: 'Waist & Core',
          subtitle: 'Rectus Abdominis (Abs)',
          defaultCategory: 'Waist',
          aliases: const ['waist', 'abs', 'abdomen', 'core', 'stomach'],
          fillPaths: [
            _buildPolyPath(const <double>[371,270,378,270,381,274,382,290,381,290,380,296,376,299,368,300,368,301,359,303,357,305,354,305,352,307,347,307,346,305,344,305,344,303,342,302,341,297,340,297,340,288,341,288,342,284,352,277,363,274,365,272,369,272], 0.115),
            _buildPolyPath(const <double>[390,270,397,270,397,271,403,272,405,274,411,275,411,276,423,281,426,284,426,286,428,288,428,297,427,297,427,300,423,306,416,307,416,306,413,306,413,305,408,304,406,302,392,299,388,296,388,293,387,293,387,275,388,275,388,272], 0.115),
            _buildPolyPath(const <double>[371,304,378,304,381,308,381,311,382,311,381,331,377,335,366,335,366,336,359,336,359,337,350,336,346,330,346,325,345,325,345,320,346,320,347,315,349,313,361,308,361,307,371,305], 0.115),
            _buildPolyPath(const <double>[390,304,397,304,397,305,404,306,404,307,409,308,409,309,411,309,411,310,413,310,421,315,422,320,423,320,423,326,422,326,422,330,418,336,407,337,407,336,402,336,402,335,392,335,388,332,387,324,386,324,386,313,387,313,387,308], 0.115),
            _buildPolyPath(const <double>[369,339,378,340,381,344,381,347,382,347,382,364,381,364,380,369,376,370,376,371,355,368,350,361,350,356,349,356,350,345,354,342,358,342,358,341,362,341,362,340,369,340], 0.115),
            _buildPolyPath(const <double>[394,339,410,341,410,342,417,344,418,349,419,349,419,356,418,356,418,361,413,368,406,369,406,370,396,370,396,371,390,370,388,368,387,360,386,360,387,344,390,340,394,340], 0.115),
            _buildPolyPath(const <double>[355,373,373,375,373,376,378,377,378,379,380,380,380,384,381,384,381,388,382,388,382,460,381,460,380,467,377,467,370,459,370,457,366,451,366,448,364,446,364,443,362,441,362,438,361,438,361,435,359,432,359,428,357,425,357,421,356,421,356,417,355,417,355,413,354,413,354,408,353,408,353,403,352,403,352,398,351,398,351,379], 0.115),
            _buildPolyPath(const <double>[408,373,414,374,416,376,416,380,417,380,417,397,416,397,414,413,413,413,411,425,410,425,409,432,408,432,405,444,403,446,403,449,402,449,397,461,395,462,395,464,393,466,389,467,387,464,387,457,386,457,387,385,388,385,389,379,392,376,408,374], 0.115),
          ],
        ),
        BodyMuscleZone(
          id: 'quads',
          displayName: 'Thigh',
          subtitle: 'Quadriceps & Adductors',
          defaultCategory: 'Thigh',
          aliases: const ['thigh', 'thighs', 'quads', 'quad', 'leg', 'legs'],
          fillPaths: [
            _buildPolyPath(const <double>[313,402,315,403,315,405,318,408,319,412,321,413,322,417,327,422,327,424,329,425,329,427,331,428,331,430,333,432,333,435,334,435,334,438,336,441,336,447,337,447,338,467,339,467,339,474,340,474,341,483,339,482,338,478,336,477,333,470,331,469,328,462,326,461,324,455,322,454,322,452,320,450,318,442,316,440,314,428,313,428,313,422,312,422,312,403], 0.115),
            _buildPolyPath(const <double>[454,402,456,405,456,420,455,420,455,427,454,427,452,440,450,442,450,445,449,445,447,452,444,455,442,461,440,462,440,464,437,467,437,469,435,470,434,474,432,475,432,477,428,481,431,447,432,447,432,441,434,438,434,434,435,434,437,428,439,427,439,425,441,424,441,422,446,417,447,413,451,409], 0.115),
            _buildPolyPath(const <double>[306,416,307,416,307,420,308,420,308,429,309,429,309,434,310,434,308,450,307,450,306,456,304,458,304,461,303,461,290,489,288,490,292,471,294,468,295,460,297,457,297,453,298,453,298,449,299,449,299,445,300,445,300,441,301,441,301,436,302,436,302,431,303,431], 0.115),
            _buildPolyPath(const <double>[461,416,463,419,466,437,467,437,467,442,468,442,470,454,472,457,472,461,474,464,474,468,476,471,476,476,478,479,480,490,478,489,478,487,477,487,477,485,476,485,476,483,475,483,475,481,474,481,474,479,473,479,473,477,472,477,472,475,471,475,471,473,470,473,470,471,469,471,469,469,468,469,468,467,463,459,463,456,462,456,462,453,460,450,458,434,459,434], 0.115),
            _buildPolyPath(const <double>[342,445,347,450,347,452,349,453,351,458,354,460,354,462,357,465,358,469,360,470,363,478,365,479,365,481,368,485,368,488,370,490,370,493,372,495,372,499,373,499,373,503,374,503,375,515,376,515,376,537,375,537,375,547,374,547,374,554,373,554,371,568,369,565,368,552,367,552,366,544,364,541,364,536,363,536,358,518,357,518,356,513,354,511,354,508,352,506,350,496,348,493,348,489,346,486,346,481,345,481,345,477,344,477,343,462,342,462], 0.115),
            _buildPolyPath(const <double>[425,445,426,445,426,460,425,460,425,469,424,469,422,486,420,489,420,493,418,496,416,506,414,508,414,511,412,513,412,516,410,518,410,521,409,521,409,524,408,524,408,527,407,527,407,530,406,530,406,533,404,536,404,540,403,540,402,548,401,548,401,553,400,553,399,565,398,565,398,569,397,569,395,556,394,556,393,541,392,541,392,513,393,513,394,501,395,501,398,489,399,489,406,473,408,472,408,470,409,470,410,466,412,465,412,463,414,462,415,458,417,457,417,455,420,453,420,451,422,450,422,448], 0.115),
            _buildPolyPath(const <double>[314,449,315,449,321,463,323,464,323,466,327,470,328,474,332,478,333,482,335,483,336,487,338,488,338,490,339,490,339,492,344,500,346,508,348,510,348,517,349,517,349,540,348,540,348,546,347,546,347,551,346,551,344,563,343,563,340,575,338,577,338,580,336,582,336,585,334,587,334,590,332,592,332,595,327,603,325,603,323,601,323,599,318,591,318,588,315,584,313,576,311,574,311,571,310,571,310,568,309,568,309,565,308,565,308,562,307,562,307,559,306,559,306,556,304,553,304,548,303,548,302,540,301,540,301,536,300,536,299,522,298,522,299,483,300,483,302,473,303,473], 0.115),
            _buildPolyPath(const <double>[453,449,455,450,455,452,458,456,458,459,459,459,459,461,460,461,460,463,461,463,461,465,466,473,466,476,467,476,467,479,469,482,470,522,469,522,469,529,468,529,466,545,464,548,464,553,462,556,462,560,460,562,460,566,458,568,457,574,455,576,455,579,452,583,451,589,450,589,445,601,443,603,441,603,440,600,438,599,438,596,437,596,437,594,434,590,434,587,431,583,430,577,428,575,428,572,427,572,427,569,426,569,426,566,424,563,424,559,422,556,422,550,421,550,421,546,420,546,420,540,419,540,418,526,419,526,420,511,421,511,423,502,424,502,430,488,432,487,434,481,436,480,436,478,440,474,441,470,443,469,444,465,448,461], 0.115),
            _buildPolyPath(const <double>[291,497,292,497,293,524,294,524,294,530,295,530,296,540,297,540,297,544,298,544,298,549,299,549,300,556,301,556,308,580,309,580,310,585,312,587,312,590,313,590,313,593,314,593,314,596,315,596,315,599,317,602,317,607,318,607,318,615,319,615,318,628,317,628,317,633,316,633,316,636,315,636,315,639,314,639,312,646,310,646,310,644,309,644,309,641,308,641,308,638,307,638,306,633,304,631,304,628,303,628,303,626,300,622,300,619,296,613,296,610,294,608,294,604,292,602,292,598,291,598,289,587,288,587,286,571,285,571,285,564,284,564,284,548,283,548,284,523,285,523,287,508,288,508], 0.115),
            _buildPolyPath(const <double>[476,497,478,499,478,502,479,502,479,505,481,508,483,522,484,522,484,533,485,533,484,565,483,565,482,578,481,578,480,587,479,587,478,595,476,598,476,602,474,604,474,607,473,607,472,613,468,619,468,622,464,628,464,631,460,637,458,646,456,646,455,641,454,641,453,636,452,636,451,628,450,628,450,608,451,608,451,603,453,600,454,593,456,591,456,587,458,585,458,582,459,582,460,577,462,575,464,565,466,563,466,559,467,559,469,549,470,549,470,544,472,541,472,535,473,535,474,524,475,524,475,515,476,515], 0.115),
            _buildPolyPath(const <double>[355,530,356,530,356,533,358,535,358,539,360,542,360,547,361,547,363,562,364,562,365,582,366,582,366,606,365,606,364,626,363,626,363,631,362,631,360,643,358,645,358,648,357,648,357,651,354,655,354,658,352,659,351,663,349,663,347,658,345,657,338,641,337,641,337,638,336,638,335,629,334,629,334,610,335,610,335,604,336,604,338,592,340,590,342,581,344,579,344,576,345,576,345,573,346,573,346,570,347,570,347,567,348,567,348,564,350,561,350,556,351,556,353,542,354,542], 0.115),
            _buildPolyPath(const <double>[412,530,414,532,414,542,415,542,418,560,420,563,420,567,421,567,424,579,425,579,426,584,428,586,428,590,429,590,429,593,431,596,433,610,434,610,434,628,433,628,432,637,431,637,430,643,429,643,429,645,428,645,428,647,427,647,427,649,426,649,426,651,425,651,424,655,422,656,419,663,417,663,417,661,415,660,414,655,410,649,410,646,409,646,409,643,407,640,405,627,404,627,403,608,402,608,402,581,403,581,404,562,405,562,407,546,408,546,408,542,409,542], 0.115),
          ],
        ),
        BodyMuscleZone(
          id: 'calves',
          displayName: 'Calf',
          subtitle: 'Tibialis & Gastrocnemius',
          defaultCategory: 'Calf',
          aliases: const ['calf', 'calves', 'shin'],
          fillPaths: [
            _buildPolyPath(const <double>[311,669,312,669,313,674,314,674,315,683,316,683,316,686,318,689,318,693,320,696,320,700,321,700,321,704,322,704,322,708,323,708,323,713,324,713,325,750,324,750,322,766,321,766,321,770,320,770,317,782,316,782,312,792,310,793,310,795,306,798,305,795,303,794,300,786,299,786,299,783,297,781,297,778,295,776,294,769,292,766,291,753,290,753,290,736,291,736,291,728,292,728,294,714,295,714,300,696,303,692,305,684,306,684,308,677,310,675], 0.115),
            _buildPolyPath(const <double>[455,669,457,670,457,673,460,677,460,680,463,684,463,687,464,687,465,692,467,694,467,697,469,699,469,702,470,702,470,705,471,705,471,708,472,708,472,711,474,714,474,718,475,718,476,729,477,729,477,738,478,738,477,759,476,759,474,772,473,772,472,778,470,780,469,786,468,786,465,794,462,797,460,797,458,795,458,793,456,792,456,790,455,790,455,788,450,780,450,777,449,777,449,774,447,771,447,767,446,767,445,758,444,758,444,751,443,751,443,720,444,720,446,703,447,703,449,692,451,689], 0.115),
            _buildPolyPath(const <double>[344,680,345,680,345,684,346,684,346,691,347,691,350,709,351,709,351,712,352,712,352,715,353,715,353,718,355,721,357,733,358,733,359,746,360,746,360,760,359,760,359,767,358,767,357,776,356,776,355,782,353,784,353,787,352,787,351,791,349,792,349,794,347,795,347,797,344,800,342,800,342,797,340,795,340,791,338,788,336,770,335,770,334,721,335,721,335,712,336,712,337,702,338,702,338,698,339,698], 0.115),
            _buildPolyPath(const <double>[423,680,424,680,424,683,425,683,425,686,426,686,426,689,428,691,428,695,430,698,432,712,433,712,433,721,434,721,433,769,432,769,430,787,429,787,428,794,427,794,425,800,421,797,421,795,419,794,419,792,417,791,417,789,414,785,414,782,412,780,412,776,410,773,410,769,409,769,409,762,408,762,409,737,410,737,410,732,411,732,412,724,414,721,414,717,415,717,415,714,416,714,416,711,417,711,417,708,419,705,419,701,420,701], 0.115),
            _buildPolyPath(const <double>[328,758,329,758,329,763,330,763,331,779,332,779,334,799,335,799,335,824,334,824,334,837,333,837,333,849,332,849,329,903,328,903,327,890,326,890,325,878,324,878,324,873,323,873,323,866,322,866,322,860,321,860,321,854,320,854,320,846,319,846,317,827,316,827,316,821,315,821,315,814,314,814,314,808,313,808,313,803,318,795,318,792,320,790,320,787,321,787,321,784,322,784,322,781,323,781,323,778,325,775,325,771,326,771,326,767,327,767,327,763,328,763], 0.115),
            _buildPolyPath(const <double>[439,758,440,758,440,764,441,764,442,772,443,772,448,790,449,790,451,797,455,803,453,821,452,821,452,827,451,827,451,833,450,833,450,840,449,840,449,846,448,846,448,853,447,853,447,858,446,858,445,871,444,871,444,877,443,877,443,883,442,883,442,889,441,889,440,903,439,903,436,850,435,850,435,838,434,838,434,823,433,823,433,807,432,807], 0.115),
          ],
        ),
      ],
    );
  }

  static _BodyGeometry _buildMaleBack() {
    final Path silhouette = _buildPolyPath(const <double>[378,18,386,18,398,23,407,24,414,31,416,39,425,44,426,53,431,57,429,81,431,81,433,85,433,90,426,110,421,112,419,117,420,143,428,150,448,161,466,174,485,175,500,180,501,182,508,185,519,197,527,217,527,253,537,268,546,291,546,317,550,326,566,345,574,360,580,382,583,409,592,436,597,445,616,451,622,458,642,470,642,476,640,478,627,480,628,492,645,513,645,518,643,521,633,522,633,534,629,537,625,537,624,535,616,535,612,542,606,541,601,532,594,532,594,534,591,536,586,535,581,525,575,499,567,483,564,458,562,457,562,454,550,436,521,403,512,390,505,374,499,339,497,334,485,319,478,302,470,302,454,336,448,359,448,374,455,398,458,402,466,424,472,454,486,494,491,529,491,565,489,582,479,621,469,648,466,668,469,692,481,716,488,738,489,766,485,783,474,812,464,853,457,895,457,921,461,931,461,948,480,970,487,973,494,979,495,986,490,991,483,991,481,993,469,994,466,996,455,996,454,998,447,1000,433,999,430,996,423,994,419,990,416,982,419,949,416,929,422,911,422,870,418,841,412,814,401,791,396,769,397,747,403,725,410,710,411,691,396,641,393,593,389,577,388,563,381,563,380,567,375,597,375,622,373,639,358,691,359,710,371,743,372,773,368,789,359,807,355,820,346,875,346,907,348,919,352,928,352,937,350,941,350,966,352,972,351,987,348,992,340,995,335,999,321,1000,314,998,313,996,303,996,300,994,287,993,286,991,279,991,276,990,273,985,275,978,288,970,308,947,307,932,312,917,310,884,302,842,294,811,284,785,279,763,280,740,289,713,291,712,299,694,302,681,302,663,300,650,289,620,280,585,277,562,277,529,282,496,297,452,303,423,314,397,320,377,319,351,310,326,298,303,289,304,284,318,270,338,267,349,265,370,256,392,250,401,245,405,245,407,223,431,205,458,203,481,194,500,189,524,185,534,179,536,176,534,176,532,169,532,163,541,158,542,155,540,154,534,147,534,145,537,139,536,137,533,137,522,129,522,125,519,126,511,130,508,130,506,142,491,142,479,130,478,127,474,127,471,145,460,154,451,173,445,173,442,175,441,179,432,187,404,190,374,195,359,204,343,215,331,221,321,222,294,224,285,231,269,242,252,241,220,243,211,249,198,263,183,279,176,302,174,311,167,318,164,320,161,323,161,347,145,350,140,350,119,348,112,343,110,336,91,336,84,339,81,337,56,341,53,341,48,343,44,347,42,348,36,352,34,356,28,364,27,370,21], 0.08);
    return _BodyGeometry(
      silhouette: silhouette,
      zones: [
        BodyMuscleZone(
          id: 'traps',
          displayName: 'Traps & Neck',
          subtitle: 'Upper & Mid Trapezius',
          defaultCategory: 'Neck',
          aliases: const ['traps', 'trap', 'neck'],
          isSecondary: true,
          fillPaths: [
            _buildPolyPath(const <double>[368,118,372,118,378,122,380,129,381,129,381,134,382,134,382,314,380,312,380,309,379,309,379,306,378,306,378,303,377,303,377,300,376,300,376,297,375,297,375,294,374,294,374,291,373,291,373,288,372,288,372,285,370,282,370,278,368,275,360,224,359,224,359,220,358,220,358,217,357,217,357,214,356,214,356,211,355,211,355,208,354,208,352,202,347,197,347,195,345,193,341,192,340,190,337,190,335,188,325,186,323,184,319,184,319,183,316,183,316,182,313,182,310,180,310,178,314,174,316,174,318,171,323,169,325,166,327,166,328,164,332,163,336,159,340,158,341,156,343,156,344,154,349,152,351,149,353,149,359,143,359,141,361,140,363,133,364,133,365,120], 0.115),
            _buildPolyPath(const <double>[397,118,404,120,404,130,405,130,405,133,406,133,406,136,407,136,409,142,413,145,413,147,416,148,418,151,420,151,425,156,427,156,428,158,430,158,433,161,435,161,436,163,438,163,439,165,443,166,446,170,450,171,459,180,456,182,446,184,444,186,440,186,440,187,437,187,437,188,434,188,434,189,431,189,431,190,425,192,420,197,418,202,416,203,416,206,413,210,413,213,412,213,412,216,410,219,410,223,409,223,409,227,408,227,406,245,405,245,405,250,404,250,404,257,403,257,402,268,401,268,399,280,398,280,398,283,396,286,396,290,394,292,394,296,392,298,392,302,390,304,390,308,387,312,387,135,388,135,388,128,389,128,390,122,394,119,397,119], 0.115),
            _buildPolyPath(const <double>[359,264,361,264,363,275,356,271,356,268,359,266], 0.115),
            _buildPolyPath(const <double>[407,263,409,264,409,266,412,269,412,271,410,271,408,274,406,274], 0.115),
          ],
        ),
        BodyMuscleZone(
          id: 'lower_back',
          displayName: 'Lower Back & Waist',
          subtitle: 'Spinal Erectors & Lumbar Flanks',
          defaultCategory: 'Waist',
          aliases: const ['lower back', 'waist', 'core'],
          isSecondary: true,
          fillPaths: [
            _buildPolyPath(const <double>[321,332,325,335,325,337,334,345,334,347,340,353,340,355,344,361,346,371,334,360,334,358,328,352,328,350,325,346,325,342,323,340,323,337,321,335], 0.115),
            _buildPolyPath(const <double>[447,330,448,330,448,333,446,335,445,341,443,343,443,346,442,346,439,354,422,372,424,362,426,360,428,353,436,345,436,343,443,337,443,335,447,332], 0.115),
            _buildPolyPath(const <double>[373,310,375,311,376,317,378,319,378,324,380,327,381,347,382,347,382,427,375,420,375,418,371,415,371,413,368,412,368,410,364,407,364,405,361,403,361,401,359,400,359,398,356,395,356,392,354,389,354,380,353,380,352,368,351,368,351,364,350,364,350,360,349,360,349,356,348,356,349,350,354,345,354,343,357,341,357,339,359,338,359,336,361,335,361,333,365,329,368,321,370,320,370,317,372,316], 0.115),
            _buildPolyPath(const <double>[394,310,397,314,398,319,400,320,402,327,406,331,407,335,410,337,412,342,418,348,418,350,420,352,420,357,419,357,418,366,416,369,416,378,415,378,413,393,412,393,410,399,408,400,408,402,402,408,402,410,396,415,396,417,391,421,391,423,387,427,387,344,388,344,388,330,389,330,389,326,390,326,390,320,392,318], 0.115),
            _buildPolyPath(const <double>[329,360,343,374,343,376,346,379,346,385,345,385,345,388,337,396,328,400,327,402,322,404,317,409,317,406,318,406,319,401,321,399,321,396,322,396,322,393,324,391,324,388,325,388,325,385,327,382,327,378,328,378], 0.115),
            _buildPolyPath(const <double>[439,360,440,360,440,374,441,374,442,383,443,383,445,392,447,394,447,397,448,397,448,400,450,402,452,409,448,405,446,405,444,402,442,402,442,401,436,399,435,397,433,397,432,395,430,395,423,388,423,385,422,385,422,380,423,380,424,376], 0.115),
          ],
        ),
        BodyMuscleZone(
          id: 'shoulders',
          displayName: 'Shoulders',
          subtitle: 'Posterior Deltoids',
          defaultCategory: 'Shoulders',
          aliases: const ['shoulders', 'shoulder', 'delts', 'rear delts'],
          fillPaths: [
            _buildPolyPath(const <double>[283,183,304,184,304,185,308,185,308,186,311,186,313,188,318,189,319,192,317,192,314,196,312,196,289,221,284,223,282,226,280,226,279,228,277,228,276,230,274,230,270,234,263,237,261,240,259,240,251,248,250,241,249,241,249,234,248,234,248,225,249,225,249,219,250,219,250,214,252,212,252,208,253,208,255,202,257,201,257,199,262,195,262,193,264,193,266,190,268,190,269,188,271,188,273,186,283,184], 0.115),
            _buildPolyPath(const <double>[470,183,490,184,490,185,493,185,493,186,501,189,509,196,509,198,512,200,513,204,515,205,515,208,516,208,517,213,518,213,519,221,520,221,520,237,519,237,518,247,513,245,512,242,510,242,506,237,502,236,501,234,499,234,498,232,496,232,492,228,485,225,482,221,480,221,457,196,455,196,452,192,450,192,450,190,455,188,455,187,458,187,458,186,461,186,464,184,470,184], 0.115),
          ],
        ),
        BodyMuscleZone(
          id: 'lats',
          displayName: 'Upper Back & Lats',
          subtitle: 'Latissimus Dorsi & Teres Major',
          defaultCategory: 'Back',
          aliases: const ['back', 'lats', 'lat', 'upper back'],
          fillPaths: [
            _buildPolyPath(const <double>[327,193,336,194,340,198,342,198,344,200,344,202,347,204,347,206,351,212,351,215,353,217,354,224,356,227,357,240,358,240,358,251,357,251,356,260,352,266,345,266,342,264,338,264,336,262,330,261,330,260,320,256,319,254,315,253,310,248,308,248,297,237,297,235,295,234,295,232,292,228,292,224,307,209,307,207,311,203,313,203,318,197,320,197,324,194,327,194], 0.115),
            _buildPolyPath(const <double>[437,193,442,193,442,194,445,194,448,197,452,198,457,204,459,204,463,208,463,210,468,214,468,216,477,224,477,227,476,227,476,230,473,233,473,235,470,237,470,239,464,245,462,245,458,250,453,252,452,254,450,254,450,255,448,255,448,256,446,256,446,257,444,257,436,262,426,264,423,266,416,266,412,260,411,249,410,249,414,222,415,222,416,216,417,216,422,204,424,203,424,201,429,196,431,196,433,194,437,194], 0.115),
            _buildPolyPath(const <double>[296,248,298,248,299,250,301,250,303,253,310,256,311,258,317,260,318,262,321,262,321,263,326,264,328,266,331,266,331,267,334,267,334,268,337,268,340,270,344,270,344,271,347,271,347,272,354,274,356,277,358,277,360,279,360,281,367,288,368,293,370,295,370,306,368,309,368,313,367,313,366,318,365,318,363,324,361,325,360,329,358,330,356,335,353,337,353,339,346,346,342,346,332,336,332,334,326,329,326,327,319,320,318,316,315,314,314,310,312,309,308,300,306,299,306,296,304,295,304,292,301,288,298,274,297,274,297,270,296,270,296,258,295,258], 0.115),
            _buildPolyPath(const <double>[471,248,473,248,474,258,473,258,472,272,471,272,470,280,469,280,468,286,466,288,466,291,465,291,459,305,457,306,457,308,453,312,452,316,449,318,449,320,446,322,446,324,443,326,443,328,438,332,438,334,434,337,434,339,426,347,424,347,424,346,422,346,422,344,420,344,420,342,412,334,412,332,408,328,408,326,407,326,407,324,402,316,402,313,401,313,400,307,399,307,399,302,398,302,398,297,400,295,400,292,401,292,403,286,405,285,405,283,416,273,424,271,424,270,428,270,428,269,431,269,431,268,434,268,434,267,437,267,440,265,443,265,447,262,450,262,451,260,459,257,460,255,464,254,465,252,467,252], 0.115),
          ],
        ),
        BodyMuscleZone(
          id: 'triceps',
          displayName: 'Triceps & Arms',
          subtitle: 'Triceps Brachii',
          defaultCategory: 'Biceps',
          aliases: const ['triceps', 'tricep', 'biceps', 'arm', 'arms'],
          fillPaths: [
            _buildPolyPath(const <double>[275,237,282,238,284,245,285,245,285,248,286,248,286,262,285,262,284,268,283,268,282,272,280,273,280,275,270,285,268,285,266,288,264,288,262,291,260,291,258,294,256,294,246,304,246,301,245,301,246,282,247,282,247,278,248,278,248,274,249,274,252,262,253,262,256,254,260,250,260,248,267,241,269,241,270,239,275,238], 0.115),
            _buildPolyPath(const <double>[488,237,494,237,494,238,500,240,511,251,511,253,516,261,519,273,520,273,520,278,521,278,521,282,522,282,522,291,523,291,523,303,521,303,510,292,508,292,507,290,505,290,504,288,499,286,494,280,492,280,492,278,487,273,487,271,484,267,483,261,482,261,482,251,483,251,483,246,484,246,485,240], 0.115),
            _buildPolyPath(const <double>[246,262,247,262,247,264,246,264,246,268,245,268,243,280,242,280,242,292,241,292,242,310,241,310,240,316,238,318,236,336,235,336,233,322,232,322,231,313,230,313,230,307,229,307,229,296,230,296,232,284,233,284,238,272,240,271,240,269,242,268,242,266], 0.115),
            _buildPolyPath(const <double>[520,260,522,261,522,263,527,267,527,269,531,273,531,275,536,283,536,286,538,289,538,294,539,294,539,312,538,312,533,335,532,335,532,325,531,325,530,317,529,317,528,310,527,310,526,281,525,281,524,271,523,271,522,264,521,264], 0.115),
            _buildPolyPath(const <double>[286,272,287,272,287,274,286,274,286,286,285,286,283,298,281,300,281,304,280,304,276,314,274,315,274,317,270,321,270,323,266,326,266,328,251,343,242,347,242,345,241,345,241,325,242,325,242,320,244,318,244,315,245,315,247,309,260,295,262,295,269,288,271,288,276,282,278,282,278,280,281,279,281,277], 0.115),
            _buildPolyPath(const <double>[482,272,486,275,486,277,497,288,499,288,506,295,508,295,513,301,515,301,518,304,518,306,521,308,521,310,523,311,524,316,526,318,527,330,528,330,527,346,520,344,511,335,509,335,506,332,506,330,501,326,501,324,497,321,494,314,492,313,492,310,490,309,490,307,488,305,488,302,487,302,487,299,485,296,485,292,484,292,484,287,483,287,483,282,482,282], 0.115),
          ],
        ),
        BodyMuscleZone(
          id: 'forearms',
          displayName: 'Forearm',
          subtitle: 'Forearm Extensors',
          defaultCategory: 'Forearm',
          aliases: const ['forearm', 'forearms'],
          fillPaths: [
            _buildPolyPath(const <double>[227,325,228,325,228,329,229,329,230,343,231,343,231,360,230,360,230,366,228,369,228,373,223,381,223,384,219,388,218,392,216,393,216,395,214,396,214,398,212,399,210,404,207,406,205,411,202,413,200,418,197,420,197,422,195,423,195,425,193,426,193,428,191,429,191,431,189,432,187,437,184,439,184,436,185,436,185,433,187,431,187,428,188,428,188,425,190,423,190,419,192,416,192,412,193,412,193,407,194,407,194,403,195,403,195,396,196,396,197,378,198,378,198,374,199,374,199,370,200,370,202,361,203,361,206,353,208,352,209,348,212,346,212,344,215,342,215,340,219,337,219,335,223,332,223,330,227,327], 0.115),
            _buildPolyPath(const <double>[540,326,543,327,543,329,547,332,547,334,551,337,551,339,559,347,559,349,561,350,561,352,562,352,562,354,563,354,563,356,568,364,569,371,571,374,571,380,572,380,574,404,575,404,578,419,579,419,579,422,580,422,580,425,581,425,581,428,583,430,583,433,585,435,586,440,584,439,582,434,579,432,577,427,574,425,572,420,569,418,569,416,567,415,565,410,559,404,559,402,557,401,557,399,555,398,555,396,551,392,550,388,546,384,546,382,543,378,543,375,540,371,538,357,537,357,537,343,538,343], 0.115),
            _buildPolyPath(const <double>[259,342,261,342,261,343,260,343,260,348,259,348,258,363,257,363,257,368,256,368,256,372,255,372,254,378,252,380,252,383,250,384,249,388,247,389,245,394,242,396,242,398,237,402,237,404,215,426,215,428,208,434,208,436,203,440,203,442,195,450,195,447,199,441,199,438,200,438,200,436,201,436,201,434,202,434,202,432,203,432,203,430,204,430,204,428,205,428,205,426,206,426,206,424,207,424,207,422,208,422,208,420,209,420,209,418,210,418,210,416,211,416,211,414,212,414,212,412,213,412,213,410,214,410,214,408,215,408,215,406,216,406,216,404,217,404,217,402,218,402,218,400,219,400,234,368,236,367,238,362,241,360,241,358,251,348,253,348,255,345,257,345], 0.115),
            _buildPolyPath(const <double>[508,341,511,344,513,344,517,349,519,349,526,356,526,358,530,361,530,363,534,367,534,369,537,372,537,374,538,374,538,376,539,376,539,378,540,378,540,380,541,380,541,382,542,382,542,384,543,384,543,386,544,386,544,388,545,388,545,390,546,390,546,392,547,392,547,394,548,394,548,396,549,396,549,398,550,398,550,400,551,400,551,402,552,402,552,404,553,404,553,406,554,406,554,408,555,408,555,410,556,410,556,412,557,412,557,414,558,414,558,416,559,416,559,418,560,418,575,450,572,449,572,447,561,436,561,434,542,415,542,413,533,405,533,403,528,399,528,397,524,394,524,392,522,391,522,389,518,385,517,380,516,380,514,373,513,373,512,365,511,365,511,358,510,358], 0.115),
          ],
        ),
        BodyMuscleZone(
          id: 'glutes',
          displayName: 'Glutes & Hips',
          subtitle: 'Gluteus Maximus & Medius',
          defaultCategory: 'Glutes',
          aliases: const ['glutes', 'glute', 'hips', 'hip', 'butt'],
          fillPaths: [
            _buildPolyPath(const <double>[334,406,346,406,346,407,352,408,352,409,358,411,360,414,362,414,373,426,373,428,376,431,376,434,378,436,379,443,380,443,381,461,380,461,380,466,379,466,379,470,377,472,377,475,375,476,373,481,366,488,364,488,363,490,361,490,359,492,353,493,353,494,347,494,347,495,335,494,335,493,332,493,332,492,324,489,316,480,316,478,313,474,312,468,311,468,311,464,310,464,310,442,311,442,311,436,312,436,314,426,315,426,318,418,321,416,321,414,325,410,327,410,331,407,334,407], 0.115),
            _buildPolyPath(const <double>[423,406,434,406,434,407,440,408,450,417,450,419,452,420,453,425,455,427,455,430,457,433,457,438,458,438,458,444,459,444,459,461,458,461,457,471,456,471,456,474,455,474,453,480,450,482,450,484,446,488,444,488,440,492,437,492,434,494,428,494,428,495,412,493,412,492,407,491,404,488,402,488,393,478,393,476,390,472,389,466,388,466,388,459,387,459,388,443,389,443,391,434,392,434,395,426,398,424,398,422,406,414,408,414,412,410,415,410,415,409,417,409,419,407,423,407], 0.115),
            _buildPolyPath(const <double>[303,462,305,464,305,470,306,470,306,475,307,475,307,479,309,482,310,491,309,491,307,503,306,503,306,505,303,509,303,512,300,516,300,519,298,521,298,524,297,524,297,527,296,527,296,530,295,530,295,533,294,533,294,536,292,539,292,543,291,543,291,547,290,547,290,551,289,551,289,557,288,557,288,564,287,564,287,549,286,549,287,512,288,512,289,502,290,502,294,487,296,485,301,468,303,466], 0.115),
            _buildPolyPath(const <double>[464,463,466,464,469,476,472,480,475,491,477,493,479,504,480,504,480,509,481,509,481,516,482,516,482,560,480,558,480,551,479,551,478,542,477,542,477,539,475,536,475,532,473,530,470,518,465,510,465,507,462,503,462,500,461,500,460,494,459,494,459,485,460,485,461,477,463,474], 0.115),
          ],
        ),
        BodyMuscleZone(
          id: 'hamstrings',
          displayName: 'Thigh',
          subtitle: 'Hamstrings & Posterior Thigh',
          defaultCategory: 'Thigh',
          aliases: const ['thigh', 'thighs', 'hamstrings', 'legs'],
          fillPaths: [
            _buildPolyPath(const <double>[370,499,371,499,372,504,373,504,375,518,376,518,376,549,375,549,375,559,374,559,372,576,371,576,370,553,369,553,369,544,368,544,368,536,367,536,367,528,366,528,366,501,368,501], 0.115),
            _buildPolyPath(const <double>[397,500,400,500,403,502,403,527,402,527,402,538,401,538,398,574,396,573,396,568,395,568,394,553,393,553,393,539,392,539,393,515,394,515,394,510,395,510], 0.115),
            _buildPolyPath(const <double>[440,500,450,501,453,504,453,506,455,507,455,509,457,510,457,512,458,512,458,514,459,514,459,516,464,524,464,527,466,529,466,532,467,532,467,535,469,538,469,543,470,543,471,552,472,552,472,559,473,559,474,585,473,585,472,606,471,606,468,628,467,628,467,632,465,635,463,648,461,651,460,660,459,660,458,665,457,665,456,656,455,656,455,652,454,652,454,648,453,648,453,643,451,640,451,636,450,636,447,622,445,620,441,606,437,600,435,592,434,592,434,590,429,582,429,579,426,575,426,572,425,572,423,565,421,563,421,560,419,558,419,555,418,555,418,552,417,552,417,549,416,549,416,546,414,543,412,528,411,528,411,517,412,517,412,511,413,511,413,507,414,507,415,503,430,503,430,502,435,502,435,501,440,501], 0.115),
            _buildPolyPath(const <double>[324,499,329,500,329,501,333,501,333,502,353,503,354,504,356,511,357,511,357,514,358,514,358,534,357,534,356,544,355,544,354,551,353,551,353,554,351,556,349,565,346,569,344,577,340,583,340,586,336,592,336,595,331,603,331,606,328,610,328,613,327,613,326,618,324,620,324,623,322,625,320,635,319,635,319,638,317,641,317,645,315,648,315,653,314,653,312,665,310,666,310,661,309,661,306,645,304,642,304,638,303,638,303,634,302,634,302,630,301,630,301,626,300,626,300,621,299,621,299,616,298,616,298,610,297,610,296,591,295,591,295,570,296,570,296,559,297,559,299,543,300,543,300,539,301,539,304,527,306,525,306,522,307,522,312,510,316,506,316,504], 0.115),
            _buildPolyPath(const <double>[361,540,363,542,365,563,366,563,367,590,368,590,368,617,367,617,367,628,366,628,366,635,365,635,363,648,362,648,359,660,357,662,357,665,355,667,355,670,354,670,354,672,349,680,346,669,345,669,344,661,342,658,341,649,340,649,339,634,338,634,338,614,339,614,339,606,340,606,340,601,341,601,343,589,344,589,344,586,345,586,346,581,348,579,348,576,350,574,350,571,352,569,352,566,355,562,355,559,356,559,356,556,357,556,357,553,358,553,358,550,359,550,359,547,361,544], 0.115),
            _buildPolyPath(const <double>[408,539,409,539,409,543,410,543,414,558,417,562,417,565,419,567,421,575,422,575,424,582,426,584,426,587,427,587,427,590,429,593,429,597,430,597,430,601,431,601,432,614,433,614,433,630,432,630,431,645,430,645,430,650,429,650,429,654,428,654,428,659,427,659,427,662,426,662,426,665,425,665,425,668,424,668,424,671,423,671,423,674,422,674,422,677,420,680,419,680,419,677,418,677,418,675,413,667,413,664,410,660,410,657,409,657,409,654,408,654,408,651,407,651,407,648,405,645,405,640,404,640,403,630,402,630,402,620,401,620,402,574,403,574,403,565,404,565,405,551,406,551], 0.115),
          ],
        ),
        BodyMuscleZone(
          id: 'calves',
          displayName: 'Calf',
          subtitle: 'Gastrocnemius & Soleus',
          defaultCategory: 'Calf',
          aliases: const ['calf', 'calves'],
          fillPaths: [
            _buildPolyPath(const <double>[313,690,315,690,316,693,318,694,318,696,322,702,322,705,324,707,325,713,326,713,328,726,329,726,329,735,330,735,330,752,329,752,329,761,328,761,327,771,326,771,322,786,321,786,319,792,317,793,317,795,315,796,315,798,310,803,307,803,304,801,304,799,299,794,299,792,298,792,298,790,297,790,297,788,292,780,291,774,290,774,289,765,288,765,288,742,289,742,289,737,290,737,294,722,295,722,301,708,303,707,304,703,306,702,306,700,308,699,310,694,313,692], 0.115),
            _buildPolyPath(const <double>[340,690,342,691,342,693,347,701,347,704,349,705,349,708,354,716,354,719,356,721,356,724,357,724,358,729,359,729,360,734,361,734,361,738,362,738,363,746,364,746,364,751,365,751,365,771,364,771,363,781,362,781,362,784,361,784,361,787,359,789,357,796,355,797,355,799,353,800,353,802,350,805,348,805,346,803,346,801,342,795,339,781,338,781,338,777,337,777,336,762,335,762,335,717,336,717,336,709,337,709,337,703,338,703], 0.115),
            _buildPolyPath(const <double>[427,690,428,690,428,694,429,694,429,698,430,698,430,702,431,702,432,714,433,714,434,753,433,753,433,766,432,766,432,773,431,773,429,788,428,788,428,791,426,793,426,796,425,796,422,804,419,805,414,800,414,798,413,798,413,796,408,788,407,782,406,782,405,771,404,771,404,750,405,750,405,744,406,744,406,740,407,740,411,725,413,723,413,720,417,714,417,711,420,707,420,704,421,704], 0.115),
            _buildPolyPath(const <double>[454,690,458,693,458,695,460,696,460,698,464,702,465,706,467,707,467,709,468,709,468,711,469,711,469,713,474,721,474,724,476,726,476,729,477,729,477,732,479,735,480,746,481,746,481,762,480,762,479,773,478,773,476,781,475,781,469,795,466,797,466,799,462,803,457,802,454,799,454,797,451,795,451,793,449,792,448,787,447,787,445,780,444,780,444,777,443,777,443,773,442,773,441,765,440,765,440,759,439,759,439,731,440,731,441,720,442,720,443,712,444,712,445,706,448,702,448,699,450,698,450,696], 0.115),
            _buildPolyPath(const <double>[331,772,332,772,332,777,333,777,333,782,334,782,334,787,335,787,337,799,338,799,339,806,340,806,341,811,342,811,342,818,341,818,341,824,340,824,336,862,335,862,332,915,330,918,326,894,325,894,325,888,324,888,324,883,323,883,323,878,322,878,321,866,320,866,320,861,319,861,318,849,317,849,317,844,316,844,316,839,315,839,315,833,314,833,314,828,313,828,313,822,312,822,312,817,311,817,311,812,315,809,315,807,318,805,319,801,321,800,321,798,325,792,325,789,327,787,327,784,329,782], 0.115),
            _buildPolyPath(const <double>[437,773,438,773,438,777,439,777,442,789,443,789,449,803,454,808,454,810,457,812,457,819,456,819,455,831,454,831,453,842,452,842,452,847,451,847,450,859,449,859,446,881,445,881,443,897,442,897,442,902,441,902,441,907,440,907,440,912,439,912,438,918,437,918,437,909,436,909,436,894,435,894,433,858,432,858,432,850,431,850,429,828,428,828,428,821,427,821,427,810,428,810,428,807,429,807,429,804,431,801], 0.115),
          ],
        ),
      ],
    );
  }

  static _BodyGeometry _buildFemaleFront() {
    final Path silhouette = _buildPolyPath(const <double>[377,19,389,19,401,24,409,32,412,41,416,42,424,50,432,67,433,94,436,97,436,108,430,122,422,128,421,133,416,140,416,158,420,170,431,179,444,185,458,189,470,189,480,192,489,197,498,207,503,217,508,234,508,267,514,276,522,294,529,329,546,350,557,370,562,385,566,406,578,438,580,439,581,444,585,450,604,458,612,467,625,475,629,480,629,483,625,487,613,487,613,494,621,504,629,519,629,524,627,526,617,527,617,537,612,541,608,540,607,538,600,538,597,544,591,544,586,536,579,536,578,538,572,537,567,527,562,502,555,485,553,475,553,461,538,436,520,416,520,414,511,406,511,404,506,400,497,387,490,367,485,343,472,323,467,309,460,309,458,318,447,341,444,353,445,375,453,392,457,396,459,402,461,403,474,429,477,432,492,472,496,497,496,530,488,581,478,617,465,653,463,666,464,690,475,720,478,733,478,772,469,807,452,858,446,890,446,912,449,919,449,938,462,959,468,965,478,971,481,980,480,983,475,987,470,987,463,990,441,992,438,994,424,994,419,992,413,986,409,974,412,961,411,942,413,937,411,918,416,900,417,867,410,818,401,792,397,772,398,743,408,712,409,697,397,653,394,624,394,595,389,570,389,561,382,561,381,564,376,598,376,627,374,648,362,692,362,710,370,734,373,749,373,772,368,796,361,815,354,857,354,899,359,918,358,959,361,976,356,987,351,992,346,994,331,994,326,991,307,990,292,985,290,981,292,972,296,968,300,967,311,956,317,947,322,936,321,921,324,913,324,887,321,870,313,839,311,837,311,833,297,792,291,757,294,726,307,689,307,661,303,645,290,609,282,578,277,553,274,524,275,490,279,470,285,452,294,434,294,431,296,430,306,409,318,391,326,372,325,347,310,310,303,310,297,326,295,327,284,347,280,370,273,388,265,400,260,404,260,406,250,415,250,417,236,432,218,461,218,475,216,485,208,505,204,525,200,535,197,538,184,536,179,544,173,544,170,538,163,538,160,541,155,539,154,527,145,527,141,523,141,519,145,511,156,496,155,487,146,487,142,484,143,477,156,469,168,457,186,450,189,446,202,415,209,385,215,368,222,355,237,336,242,327,249,292,262,268,262,236,270,211,279,201,279,199,285,195,296,190,316,188,317,186,317,177,314,171,314,158,321,140,332,125,332,116,328,108,328,98,330,94,332,94,331,72,335,58,346,44,356,39,357,34,366,24], 0.08);
    return _BodyGeometry(
      silhouette: silhouette,
      zones: [
        BodyMuscleZone(
          id: 'neck',
          displayName: 'Neck',
          subtitle: 'Neck & Clavicle Line',
          defaultCategory: 'Neck',
          aliases: const ['neck', 'traps'],
          isSecondary: true,
          fillPaths: [
            _buildPolyPath(const <double>[360,147,369,156,369,159,370,159,370,162,372,165,372,169,373,169,373,173,374,173,374,177,375,177,375,183,376,183,376,187,377,187,380,206,376,202,376,200,371,192,371,189,369,187,369,184,368,184,368,181,366,178,366,174,365,174,365,170,364,170,364,166,363,166], 0.115),
            _buildPolyPath(const <double>[408,146,409,146,409,154,408,154,405,174,404,174,399,192,398,192,394,202,390,206,393,185,394,185,394,181,395,181,395,176,396,176,396,171,398,168,399,160,400,160,402,153,408,148], 0.115),
            _buildPolyPath(const <double>[353,175,354,175,353,182,352,182,350,188,348,189,348,191,343,196,338,197,338,196,323,194,324,192,327,192,329,190,332,190,332,189,342,185,343,183,348,181], 0.115),
            _buildPolyPath(const <double>[359,165,360,165,360,169,361,169,363,182,365,184,365,188,366,188,366,191,368,194,369,202,347,198,350,195,350,193,352,192,352,190,354,189,354,186,356,184], 0.115),
            _buildPolyPath(const <double>[410,165,411,165,414,184,415,184,418,192,420,193,420,195,423,198,405,201,405,202,400,202,401,196,402,196,402,193,403,193,403,190,404,190,404,187,405,187,405,184,407,181], 0.115),
            _buildPolyPath(const <double>[416,175,422,181,427,183,428,185,430,185,438,190,441,190,441,191,445,192,446,194,440,194,440,195,428,197,420,188,418,181,417,181,417,178,416,178], 0.115),
          ],
        ),
        BodyMuscleZone(
          id: 'obliques',
          displayName: 'Hips & Obliques',
          subtitle: 'Hourglass Obliques & Side Core',
          defaultCategory: 'Hips',
          aliases: const ['hips', 'hip', 'obliques'],
          isSecondary: true,
          fillPaths: [
            _buildPolyPath(const <double>[315,296,322,302,323,307,324,307,328,317,330,318,330,320,325,319,320,315,318,308,317,308,317,305,316,305], 0.115),
            _buildPolyPath(const <double>[454,296,456,296,456,297,455,297,455,303,454,303,451,315,446,319,440,320,442,315,444,314,444,311,447,307,448,302], 0.115),
            _buildPolyPath(const <double>[327,305,342,310,342,312,344,314,344,326,339,324,333,318], 0.115),
            _buildPolyPath(const <double>[442,305,443,305,443,307,442,307,442,310,441,310,440,314,438,315,438,317,431,324,426,326,426,316,427,316,428,310,442,306], 0.115),
            _buildPolyPath(const <double>[324,323,332,323,337,328,339,328,339,330,341,330,341,332,345,336,346,346,344,344,336,341,334,338,332,338,328,334], 0.115),
            _buildPolyPath(const <double>[439,323,446,323,446,326,443,330,443,333,438,338,435,338,430,343,425,345,426,335,436,324,439,324], 0.115),
            _buildPolyPath(const <double>[331,340,333,340,338,345,342,346,343,348,345,348,347,350,347,356,348,356,347,368,343,365,343,363,340,361,340,359,338,358,338,356,334,352,334,349,333,349,332,344,331,344], 0.115),
            _buildPolyPath(const <double>[439,338,440,338,440,342,439,342,438,348,437,348,434,356,429,361,429,363,423,368,424,350], 0.115),
            _buildPolyPath(const <double>[334,359,337,361,339,366,343,369,343,371,345,372,347,379,348,379,347,400,343,396,342,392,340,391,340,389,337,386,337,384,334,380,334,377,333,377], 0.115),
            _buildPolyPath(const <double>[435,360,436,360,436,367,437,367,437,378,435,380,433,387,431,388,430,392,428,393,427,397,424,400,424,397,423,397,423,378,424,378,426,371,428,370,428,368,432,365,432,363], 0.115),
            _buildPolyPath(const <double>[330,381,331,381,332,385,334,386,335,390,337,391,339,397,341,398,343,405,344,405,344,408,346,410,348,426,349,426,349,434,350,434,349,444,340,443,340,442,334,440,333,438,331,438,330,436,328,436,325,432,323,432,321,430,321,428,318,426,316,419,315,419,316,407,317,407,321,397,323,396,324,392,326,391,328,385,330,384], 0.115),
            _buildPolyPath(const <double>[439,381,441,382,445,392,447,393,447,395,449,396,450,400,452,401,452,403,455,407,456,418,455,418,455,422,452,425,452,427,444,435,442,435,440,438,438,438,438,439,436,439,428,444,423,445,421,443,421,431,422,431,424,412,425,412,426,405,427,405,431,395,433,394,435,388,437,387], 0.115),
          ],
        ),
        BodyMuscleZone(
          id: 'shoulders',
          displayName: 'Shoulders',
          subtitle: 'Toned Anterior Deltoids',
          defaultCategory: 'Shoulders',
          aliases: const ['shoulders', 'shoulder', 'delts', 'deltoids'],
          fillPaths: [
            _buildPolyPath(const <double>[299,197,317,197,317,198,322,198,325,200,330,200,332,202,335,202,335,204,333,204,328,209,326,209,326,211,322,213,322,215,315,221,315,223,310,227,310,229,297,242,295,242,292,246,290,246,288,249,286,249,284,252,282,252,280,255,278,255,276,258,274,258,271,261,271,259,270,259,270,235,271,235,272,226,274,224,276,216,278,215,279,211,281,210,281,208,285,204,287,204,289,201,296,199,296,198,299,198], 0.115),
            _buildPolyPath(const <double>[462,196,463,197,472,197,472,198,480,200,493,213,493,215,496,219,497,225,498,225,499,233,500,233,501,250,500,250,500,259,499,260,496,259,490,253,488,253,486,250,484,250,482,247,480,247,476,242,474,242,458,226,458,224,454,221,454,219,443,208,441,208,440,206,435,204,435,202,438,202,440,200,444,200,447,198,453,198,453,197,462,197], 0.115),
          ],
        ),
        BodyMuscleZone(
          id: 'chest',
          displayName: 'Chest',
          subtitle: 'Chest & Bust Line',
          defaultCategory: 'Chest',
          aliases: const ['chest', 'bust', 'pec', 'pecs'],
          fillPaths: [
            _buildPolyPath(const <double>[342,206,358,207,358,208,365,209,365,210,371,212,372,214,374,214,374,216,376,217,376,219,378,221,379,230,380,230,380,239,381,239,381,266,380,266,380,272,379,272,378,278,377,278,375,284,373,285,373,287,368,292,366,292,365,294,363,294,359,297,352,298,352,299,332,298,332,297,324,294,316,286,316,284,314,283,314,281,311,277,311,274,310,274,310,256,311,256,312,250,309,251,308,248,304,244,302,244,311,235,311,233,320,224,320,222,330,212,332,212,334,209,336,209,338,207,342,207], 0.115),
            _buildPolyPath(const <double>[418,206,432,207,432,208,438,210,439,212,441,212,451,222,451,224,458,231,458,233,468,243,468,245,464,246,463,250,460,251,462,265,461,265,461,273,460,273,460,276,458,278,458,281,456,282,454,287,448,293,446,293,443,296,440,296,438,298,434,298,434,299,418,299,418,298,412,297,412,296,404,293,395,283,395,281,392,277,392,274,391,274,391,270,390,270,389,246,390,246,390,233,391,233,391,227,392,227,393,220,399,212,406,210,406,209,409,209,409,208,412,208,412,207,418,207], 0.115),
          ],
        ),
        BodyMuscleZone(
          id: 'biceps',
          displayName: 'Biceps',
          subtitle: 'Upper Arm & Biceps',
          defaultCategory: 'Biceps',
          aliases: const ['biceps', 'bicep', 'arm', 'arms'],
          fillPaths: [
            _buildPolyPath(const <double>[294,251,301,251,303,254,303,273,302,273,302,280,301,280,300,289,298,292,297,299,295,301,295,304,294,304,286,322,283,324,283,326,281,327,279,332,273,337,273,339,268,344,266,344,264,347,260,347,260,345,259,345,260,313,261,313,262,301,263,301,266,287,268,285,270,277,272,276,272,273,274,272,275,268,280,263,280,261,285,256,287,256,288,254,290,254], 0.115),
            _buildPolyPath(const <double>[471,250,481,253,491,262,491,264,496,269,496,271,501,279,501,282,504,286,506,296,508,299,509,310,510,310,510,320,511,320,511,347,510,348,506,347,493,334,493,332,490,330,490,328,488,327,488,325,484,321,482,315,480,314,480,311,479,311,479,309,476,305,476,302,474,300,472,290,470,287,470,281,469,281,469,277,468,277,468,268,467,268,468,252], 0.115),
            _buildPolyPath(const <double>[263,280,264,280,264,283,262,285,262,290,261,290,259,301,258,301,256,323,255,323,255,335,254,335,254,340,253,340,252,331,251,331,251,315,252,315,252,309,253,309,253,304,254,304,256,294,257,294,258,289,259,289,260,285,262,284], 0.115),
            _buildPolyPath(const <double>[507,281,512,288,512,291,513,291,515,299,516,299,517,308,518,308,520,326,519,326,519,333,518,333,517,341,516,341,516,331,515,331,514,310,513,310,512,299,511,299,511,295,510,295], 0.115),
            _buildPolyPath(const <double>[293,314,294,314,294,317,293,317,290,325,288,326,286,331,280,336,280,334,283,332,283,330,286,328,287,324,291,320], 0.115),
            _buildPolyPath(const <double>[478,317,481,320,484,327,486,328,486,330,489,332,489,334,492,337,490,337,488,335,488,333,484,330,480,321,478,320], 0.115),
          ],
        ),
        BodyMuscleZone(
          id: 'forearms',
          displayName: 'Forearm',
          subtitle: 'Lower Arm & Forearms',
          defaultCategory: 'Forearm',
          aliases: const ['forearm', 'forearms', 'wrist'],
          fillPaths: [
            _buildPolyPath(const <double>[246,333,247,333,247,339,248,339,248,360,247,360,247,366,246,366,246,370,245,370,245,374,243,376,243,379,242,379,237,391,235,392,234,396,232,397,232,399,230,400,230,402,226,406,226,408,223,410,223,412,218,417,218,419,216,420,216,422,214,423,214,425,212,426,210,431,207,433,205,438,202,440,200,445,197,447,197,445,200,441,200,438,203,434,203,431,205,429,205,426,207,424,211,409,212,409,214,396,215,396,215,392,216,392,216,387,217,387,217,383,218,383,220,374,221,374,228,358,230,357,232,352,235,350,235,348,238,346,238,344,243,339,243,337,245,336], 0.115),
            _buildPolyPath(const <double>[524,333,527,336,527,338,530,340,530,342,533,344,533,346,536,348,536,350,539,352,539,354,543,358,545,364,547,365,547,367,550,371,550,374,552,376,552,380,554,383,555,391,556,391,559,410,561,412,563,422,566,426,567,432,571,438,571,441,572,441,574,447,571,445,569,440,566,438,566,436,563,434,561,429,558,427,558,425,556,424,554,419,551,417,551,415,549,414,549,412,547,411,547,409,545,408,545,406,543,405,543,403,541,402,541,400,539,399,539,397,535,393,532,385,530,384,530,382,528,380,528,377,527,377,527,374,525,371,525,367,524,367,524,363,523,363,523,353,522,353,522,344,523,344], 0.115),
            _buildPolyPath(const <double>[277,344,278,344,278,346,276,349,273,369,272,369,270,378,269,378,266,386,264,387,262,392,258,395,258,397,248,406,248,408,233,423,233,425,230,427,230,429,227,431,227,433,224,435,224,437,221,439,219,444,216,446,216,448,211,453,211,450,215,444,215,441,216,441,216,439,217,439,217,437,218,437,218,435,219,435,219,433,220,433,220,431,221,431,236,399,238,398,238,396,241,392,241,389,243,388,249,374,251,373,252,369,254,368,256,363,264,356,264,354,266,354,270,349,272,349], 0.115),
            _buildPolyPath(const <double>[493,344,495,346,497,346,499,349,501,349,517,366,518,370,520,371,521,375,523,376,523,378,524,378,524,380,525,380,540,412,542,413,542,416,544,417,544,419,545,419,545,421,546,421,546,423,547,423,547,425,548,425,548,427,549,427,549,429,550,429,550,431,551,431,551,433,556,441,556,444,560,450,560,453,558,452,556,447,553,445,553,443,550,441,550,439,547,437,547,435,544,433,544,431,541,429,541,427,530,416,530,414,521,406,521,404,513,397,513,395,509,392,509,390,505,386,505,384,501,378,501,375,499,373], 0.115),
          ],
        ),
        BodyMuscleZone(
          id: 'abs',
          displayName: 'Waist & Core',
          subtitle: 'Defined Waist & Core',
          defaultCategory: 'Waist',
          aliases: const ['waist', 'abs', 'abdomen', 'core', 'stomach'],
          fillPaths: [
            _buildPolyPath(const <double>[376,297,379,297,382,300,382,304,383,304,382,318,379,321,371,323,371,324,367,325,366,327,362,328,361,330,353,333,351,331,351,328,350,328,350,315,351,315,352,310,355,307,357,307,358,305,360,305,361,303,363,303,367,300,376,298], 0.115),
            _buildPolyPath(const <double>[391,297,396,297,396,298,399,298,401,300,404,300,407,303,414,306,419,311,421,322,420,322,420,329,417,333,413,332,409,328,407,328,407,327,405,327,397,322,392,321,389,318,388,302,389,302,389,299], 0.115),
            _buildPolyPath(const <double>[374,327,381,327,382,331,383,331,383,353,382,353,382,356,380,358,357,360,354,356,354,341,361,334,363,334,364,332,366,332], 0.115),
            _buildPolyPath(const <double>[390,327,399,328,399,329,403,330,404,332,408,333,409,335,411,335,416,340,416,342,417,342,417,354,416,354,415,359,413,359,413,360,397,359,397,358,391,358,389,356,389,354,388,354,388,330], 0.115),
            _buildPolyPath(const <double>[373,363,381,364,381,366,383,368,382,391,380,393,368,393,368,392,358,391,356,388,356,384,355,384,355,369,356,369,356,367,358,365,362,365,362,364,373,364], 0.115),
            _buildPolyPath(const <double>[391,364,408,364,408,365,414,366,415,371,416,371,416,382,415,382,415,387,412,391,403,392,403,393,391,393,389,391,389,388,388,388,388,368], 0.115),
            _buildPolyPath(const <double>[358,397,375,398,375,399,378,399,382,404,382,409,383,409,383,479,382,479,382,481,378,481,373,476,373,474,371,473,371,471,368,467,368,464,366,462,366,459,365,459,365,456,363,453,363,449,362,449,361,441,360,441,360,437,359,437,358,426,357,426,357,418,356,418,356,400], 0.115),
            _buildPolyPath(const <double>[409,396,413,397,414,401,415,401,414,423,413,423,413,430,412,430,410,445,409,445,409,449,408,449,408,452,407,452,407,455,406,455,406,458,405,458,405,461,404,461,404,464,403,464,403,467,402,467,400,473,393,481,389,481,389,479,388,479,388,409,389,409,389,405,390,405,390,402,392,399,401,398,401,397,409,397], 0.115),
          ],
        ),
        BodyMuscleZone(
          id: 'quads',
          displayName: 'Thigh',
          subtitle: 'Sculpted Quads & Adductors',
          defaultCategory: 'Thigh',
          aliases: const ['thigh', 'thighs', 'quads', 'quad', 'leg', 'legs'],
          fillPaths: [
            _buildPolyPath(const <double>[327,448,329,448,334,454,336,454,343,461,343,463,349,468,350,472,349,472,349,475,347,478,346,486,345,486,345,484,344,484,344,482,343,482,343,480,342,480], 0.115),
            _buildPolyPath(const <double>[442,448,443,448,443,451,440,455,440,458,439,458,436,466,434,467,433,472,431,473,431,475,428,479,428,482,425,486,420,470], 0.115),
            _buildPolyPath(const <double>[319,441,320,441,320,443,321,443,321,445,322,445,322,447,323,447,323,449,324,449,324,451,325,451,325,453,326,453,326,455,327,455,327,457,328,457,328,459,329,459,329,461,330,461,330,463,331,463,331,465,332,465,332,467,333,467,333,469,334,469,334,471,339,479,339,482,343,488,351,516,350,516,347,508,345,507,340,495,338,494,338,492,337,492,337,490,336,490,336,488,335,488,335,486,334,486,334,484,333,484,333,482,328,474,328,471,325,467,325,464,324,464,324,461,322,458,322,454,320,451], 0.115),
            _buildPolyPath(const <double>[451,440,452,440,451,449,450,449,450,453,449,453,445,468,444,468,444,470,440,476,440,479,438,480,438,483,436,484,427,504,425,505,425,507,421,513,421,509,423,506,423,502,424,502,428,487,431,483,431,480,432,480,441,460,443,459,443,456,444,456], 0.115),
            _buildPolyPath(const <double>[307,429,309,430,310,437,311,437,311,456,310,456,310,462,309,462,308,470,306,473,306,477,305,477,305,480,304,480,304,483,303,483,303,486,302,486,302,489,301,489,301,492,300,492,300,495,299,495,299,498,298,498,298,501,297,501,297,504,295,507,295,511,293,514,293,519,292,519,290,533,289,533,289,539,288,539,287,556,286,556,285,547,284,547,284,539,283,539,283,531,282,531,282,499,283,499,284,484,285,484,287,471,288,471,292,456,294,454,294,451,295,451,299,441,301,440,303,434,306,432], 0.115),
            _buildPolyPath(const <double>[462,429,468,435,469,439,471,440,471,442,472,442,472,444,477,452,477,455,479,457,479,460,481,462,481,466,482,466,482,469,484,472,485,480,486,480,487,493,488,493,488,504,489,504,489,523,488,523,488,535,487,535,487,544,486,544,485,555,483,552,482,533,481,533,481,528,480,528,480,524,479,524,477,511,476,511,475,504,473,502,473,498,472,498,472,495,471,495,471,492,470,492,470,489,469,489,469,486,468,486,468,483,467,483,467,480,466,480,466,477,465,477,465,474,463,471,462,462,461,462,461,458,460,458,459,442,460,442,460,435,461,435], 0.115),
            _buildPolyPath(const <double>[353,474,361,482,361,484,364,486,364,488,366,489,366,491,368,492,368,494,372,498,372,500,374,502,374,506,375,506,375,512,376,512,376,518,377,518,377,546,376,546,375,564,374,564,372,579,371,579,371,573,370,573,370,568,369,568,369,563,368,563,365,547,363,544,361,533,360,533,360,530,359,530,359,527,357,524,356,516,355,516,355,513,354,513,354,510,353,510,353,507,351,504,351,500,349,497,349,493,348,493,349,485,350,485,351,478,352,478], 0.115),
            _buildPolyPath(const <double>[416,475,418,475,418,478,419,478,419,482,420,482,421,489,422,489,422,495,421,495,421,499,420,499,420,503,419,503,419,506,417,509,417,513,416,513,416,516,414,518,414,522,413,522,413,525,411,528,411,532,410,532,410,535,408,538,408,542,406,545,406,549,405,549,405,553,404,553,404,557,403,557,403,561,402,561,400,576,398,579,398,573,397,573,396,562,395,562,395,554,394,554,394,541,393,541,393,526,394,526,395,510,396,510,396,505,397,505,397,502,398,502,401,494,403,493,403,491,406,489,406,487,409,485,409,483,414,479,414,477], 0.115),
            _buildPolyPath(const <double>[315,451,317,452,317,456,318,456,320,465,322,467,322,470,325,474,325,477,326,477,334,495,336,496,336,498,337,498,337,500,338,500,338,502,339,502,339,504,340,504,340,506,345,514,345,517,348,521,348,524,349,524,351,532,352,532,353,543,354,543,353,563,352,563,352,568,351,568,349,580,348,580,343,598,342,598,341,603,339,605,337,614,331,623,328,622,328,620,324,616,324,614,320,608,320,605,317,601,317,598,315,596,314,590,312,588,312,585,311,585,311,582,310,582,310,579,308,576,306,564,305,564,303,547,302,547,302,538,301,538,302,506,303,506,304,495,306,492,306,488,307,488,309,478,311,475,311,471,313,468,313,464,314,464], 0.115),
            _buildPolyPath(const <double>[454,451,456,454,456,460,457,460,460,476,461,476,461,479,462,479,462,482,463,482,463,485,465,488,467,501,468,501,468,507,469,507,469,519,470,519,469,545,468,545,468,552,467,552,467,558,466,558,466,562,465,562,464,571,463,571,462,578,461,578,457,593,455,595,455,598,454,598,452,605,451,605,446,617,444,618,444,620,442,622,438,622,438,620,436,619,435,614,432,610,431,604,429,602,428,596,426,594,426,591,425,591,425,588,424,588,424,585,423,585,423,582,421,579,419,566,418,566,418,560,417,560,417,538,418,538,418,534,419,534,419,530,421,528,422,522,426,516,426,513,427,513,438,489,440,488,441,483,443,482,443,479,444,479,444,477,448,471,448,468,451,464], 0.115),
            _buildPolyPath(const <double>[295,528,296,528,296,532,297,532,298,550,299,550,299,555,300,555,300,560,301,560,301,565,302,565,305,581,306,581,306,584,308,586,308,590,310,592,310,595,312,597,314,605,316,607,316,610,319,614,320,620,322,622,323,630,324,630,324,636,325,636,324,651,323,651,322,658,321,658,318,666,316,664,313,651,311,649,307,634,305,632,305,629,304,629,304,626,303,626,303,623,302,623,302,620,300,617,300,613,298,610,298,606,296,603,295,594,294,594,291,562,292,562,292,544,293,544], 0.115),
            _buildPolyPath(const <double>[474,527,476,529,478,547,479,547,478,586,477,586,476,597,475,597,474,605,473,605,472,612,471,612,471,615,469,618,469,622,468,622,467,628,465,630,465,634,463,636,460,648,458,650,458,654,457,654,455,663,454,663,454,665,452,665,451,660,448,656,448,652,447,652,446,634,447,634,448,624,450,622,451,616,453,614,453,611,456,607,456,604,457,604,458,599,460,597,460,594,462,592,462,589,463,589,463,586,464,586,464,583,466,580,466,576,468,573,469,564,470,564,470,560,471,560,471,554,472,554,472,548,473,548], 0.115),
            _buildPolyPath(const <double>[359,553,360,553,360,556,361,556,361,559,363,562,363,566,365,569,367,586,368,586,369,624,368,624,368,637,367,637,367,645,366,645,366,652,365,652,364,661,363,661,363,664,362,664,362,667,361,667,361,670,360,670,358,676,355,677,353,675,348,663,347,663,347,660,345,658,345,655,344,655,344,652,342,649,341,638,340,638,340,620,341,620,342,610,343,610,343,607,344,607,346,598,348,596,348,593,349,593,349,590,350,590,350,587,351,587,351,584,352,584,352,581,354,578,354,574,356,571], 0.115),
            _buildPolyPath(const <double>[411,553,412,553,413,564,414,564,414,569,416,572,417,580,418,580,421,592,423,594,423,597,424,597,424,600,425,600,425,603,426,603,426,606,427,606,427,609,429,612,429,618,430,618,429,646,428,646,428,650,427,650,425,659,423,661,423,664,421,665,421,668,420,668,420,670,415,678,413,677,413,675,410,671,410,668,408,666,407,659,406,659,404,642,403,642,403,634,402,634,402,610,401,610,403,582,404,582,405,572,406,572,407,564,408,564,409,557,410,557], 0.115),
          ],
        ),
        BodyMuscleZone(
          id: 'calves',
          displayName: 'Calf',
          subtitle: 'Tibialis & Calves',
          defaultCategory: 'Calf',
          aliases: const ['calf', 'calves', 'shin'],
          fillPaths: [
            _buildPolyPath(const <double>[317,687,318,687,322,702,323,702,325,709,328,713,328,716,331,720,331,723,332,723,332,726,333,726,333,729,335,732,336,740,337,740,337,746,338,746,338,760,337,760,337,767,336,767,335,775,334,775,331,787,330,787,328,794,326,796,326,799,323,803,323,806,320,809,318,814,313,809,311,802,308,798,308,795,306,793,303,779,302,779,300,759,299,759,299,744,300,744,301,731,302,731,302,727,303,727,306,713,308,711,309,705,311,703,311,700,314,696,314,693,315,693,315,690], 0.115),
            _buildPolyPath(const <double>[453,686,454,686,455,692,458,696,458,699,460,701,460,704,462,706,462,709,464,711,464,714,465,714,465,717,467,720,467,724,468,724,468,728,469,728,469,732,470,732,470,739,471,739,471,765,470,765,469,777,468,777,467,785,466,785,462,800,461,800,461,802,460,802,460,804,459,804,459,806,454,814,449,809,449,806,445,800,445,797,443,795,443,792,441,790,441,787,439,785,439,782,438,782,438,779,436,776,434,763,433,763,434,737,435,737,436,730,437,730,438,724,440,722,441,716,442,716,442,714,445,710,445,707,448,703,448,700,450,698], 0.115),
            _buildPolyPath(const <double>[353,708,354,708,354,711,355,711,355,714,356,714,356,717,357,717,357,720,358,720,358,723,359,723,359,726,361,729,363,741,364,741,365,754,366,754,366,767,365,767,365,776,364,776,364,781,363,781,361,793,360,793,358,802,356,804,356,807,354,809,354,812,352,813,349,770,348,770,348,756,347,756,347,734,348,734,350,715,351,715], 0.115),
            _buildPolyPath(const <double>[417,708,418,708,418,711,420,714,422,728,423,728,423,764,422,764,421,787,420,787,418,812,415,808,415,805,413,803,413,800,412,800,412,797,411,797,411,794,410,794,410,791,408,788,406,774,405,774,405,761,404,761,407,738,408,738,410,727,412,725], 0.115),
            _buildPolyPath(const <double>[341,766,342,766,342,771,343,771,343,776,344,776,345,803,346,803,344,897,343,897,340,879,339,879,339,875,338,875,338,870,337,870,337,866,336,866,336,862,335,862,335,858,334,858,334,854,333,854,333,850,332,850,332,845,330,842,330,837,328,834,328,830,327,830,327,826,326,826,326,822,325,822,325,817,324,817,324,813,325,813,325,810,327,808,330,797,332,795,332,792,334,790], 0.115),
            _buildPolyPath(const <double>[429,765,430,765,430,769,431,769,431,773,433,776,435,786,437,788,438,794,441,798,442,804,443,804,445,812,446,812,446,820,445,820,445,824,444,824,444,828,443,828,443,832,442,832,442,837,441,837,441,841,440,841,437,856,436,856,436,861,435,861,435,865,434,865,434,869,433,869,433,874,432,874,429,892,428,892,428,898,427,898,426,850,425,850,425,788,426,788,426,779,427,779], 0.115),
          ],
        ),
      ],
    );
  }

  static _BodyGeometry _buildFemaleBack() {
    final Path silhouette = _buildPolyPath(const <double>[387,30,401,34,410,42,415,51,415,54,425,60,425,62,431,68,437,85,437,109,440,113,440,123,433,140,426,144,423,154,418,159,417,174,421,189,427,196,445,206,463,213,477,214,488,218,497,226,499,226,505,234,510,243,514,258,514,290,528,316,532,329,534,349,537,359,551,374,566,397,572,414,579,443,589,464,589,467,597,481,616,489,630,500,644,508,645,513,641,517,628,518,628,525,636,536,637,540,641,543,645,551,645,556,642,559,633,560,633,570,630,573,616,571,616,574,613,577,607,577,602,570,595,570,595,572,590,574,584,569,570,527,565,503,565,495,548,470,518,438,518,436,512,431,506,422,498,404,492,373,478,352,478,349,474,345,470,334,462,334,462,337,449,363,442,382,441,401,450,423,476,463,487,487,494,511,496,525,496,556,488,599,479,630,467,662,459,695,459,719,473,758,476,775,476,791,472,813,462,839,452,876,448,901,448,926,450,930,450,943,452,946,466,960,481,966,486,972,486,978,484,981,478,984,463,987,447,987,436,991,417,990,412,987,408,980,407,971,412,952,410,931,414,917,414,887,409,853,398,818,394,796,395,771,405,740,406,725,397,689,395,645,392,623,390,614,382,613,377,647,375,687,365,726,366,738,373,757,377,775,377,796,372,822,363,848,357,883,357,921,360,929,359,955,363,968,363,977,360,985,353,990,334,991,327,988,308,987,292,984,286,981,284,977,284,973,288,967,303,961,320,943,320,931,322,926,322,898,315,861,299,814,295,794,295,773,297,761,312,717,311,691,304,663,302,661,301,654,299,652,282,598,277,577,274,554,275,519,282,491,288,476,292,471,292,468,294,467,303,449,319,427,330,403,330,386,327,375,308,335,299,336,293,350,278,371,273,398,265,419,256,432,251,436,251,438,220,471,204,496,203,509,196,537,194,539,187,564,181,573,175,573,173,570,166,570,163,576,155,577,153,572,140,573,136,570,135,560,127,559,124,556,124,551,139,529,139,525,141,525,141,518,131,518,127,516,125,514,125,509,140,500,155,488,171,482,177,473,189,445,202,399,206,394,209,386,223,370,223,368,228,364,233,355,239,321,255,291,256,255,265,233,280,219,293,214,307,213,312,211,312,204,309,199,309,187,311,180,320,164,324,161,324,159,334,147,334,136,328,121,328,114,331,110,330,92,334,76,343,63,345,63,351,57,357,55,359,47,369,36,374,33], 0.08);
    return _BodyGeometry(
      silhouette: silhouette,
      zones: [
        BodyMuscleZone(
          id: 'traps',
          displayName: 'Traps & Neck',
          subtitle: 'Upper Back & Neck',
          defaultCategory: 'Neck',
          aliases: const ['traps', 'trap', 'neck'],
          isSecondary: true,
          fillPaths: [
            _buildPolyPath(const <double>[361,162,364,163,369,168,377,171,380,174,382,181,383,181,383,186,384,186,384,217,382,219,383,226,384,226,384,339,382,338,380,329,378,327,378,324,376,322,376,319,374,317,374,314,373,314,373,311,372,311,372,308,370,305,370,300,369,300,369,295,368,295,366,268,365,268,364,259,363,259,363,256,362,256,362,253,361,253,361,250,360,250,358,244,356,243,355,239,346,230,342,229,341,227,339,227,337,225,334,225,332,223,329,223,329,222,326,222,324,220,316,218,318,216,321,216,327,212,330,212,330,211,340,207,341,205,348,202,354,196,354,194,356,193,356,191,359,187,359,183,360,183,360,179,361,179], 0.115),
            _buildPolyPath(const <double>[408,162,410,162,411,183,412,183,413,189,416,192,416,194,418,195,418,197,421,200,423,200,426,204,432,206,433,208,435,208,441,212,444,212,450,216,453,216,454,218,430,227,429,229,424,231,418,237,418,239,415,241,415,243,410,251,410,254,409,254,409,257,407,260,407,264,406,264,402,302,401,302,400,309,399,309,399,312,397,314,395,323,394,323,393,328,390,332,390,336,388,338,388,222,389,222,389,218,390,218,390,212,388,213,388,181,389,181,391,174,394,171,405,166], 0.115),
          ],
        ),
        BodyMuscleZone(
          id: 'lower_back',
          displayName: 'Lower Back & Waist',
          subtitle: 'Lumbar Curve & Lower Back',
          defaultCategory: 'Waist',
          aliases: const ['lower back', 'waist', 'core'],
          isSecondary: true,
          fillPaths: [
            _buildPolyPath(const <double>[325,354,334,362,334,364,342,371,342,373,346,377,346,380,348,381,350,391,351,391,351,399,342,390,342,388,338,385], 0.115),
            _buildPolyPath(const <double>[445,353,446,353,446,356,442,362,442,365,441,365,440,370,437,374,437,377,436,377,434,384,431,386,431,388,428,390,428,392,420,400,422,385,424,383,424,380,425,380,427,374,437,364,437,362,445,355], 0.115),
            _buildPolyPath(const <double>[394,339,395,339,399,349,401,350,402,354,405,356,405,358,411,364,413,369,417,372,417,374,419,376,419,381,418,381,418,385,417,385,417,389,416,389,416,393,415,393,415,398,414,398,414,418,413,418,412,425,411,425,408,433,404,436,404,438,388,454,388,358,389,358,390,348,391,348,391,345,392,345,392,342], 0.115),
            _buildPolyPath(const <double>[377,339,378,339,378,342,380,344,380,348,382,351,383,372,384,372,384,454,382,454,382,452,369,440,369,438,365,435,365,433,363,432,363,430,359,424,358,402,357,402,357,395,356,395,356,390,355,390,355,386,354,386,354,382,353,382,353,375,354,375,355,371,362,364,362,362,365,360,365,358,367,357,367,355,371,351,371,349,372,349,372,347,375,344], 0.115),
            _buildPolyPath(const <double>[338,391,342,394,342,396,348,401,349,405,351,406,351,410,352,410,351,418,343,427,341,427,340,429,334,431,333,433,325,436,320,441,318,441,320,436,322,435,322,433,326,429,328,423,330,422,334,412,335,412,335,409,336,409,337,403,338,403,338,394,339,394], 0.115),
            _buildPolyPath(const <double>[432,392,433,392,433,401,434,401,434,405,435,405,437,414,438,414,441,422,443,423,444,427,446,428,447,432,449,433,449,435,451,436,453,441,451,441,449,438,442,435,441,433,428,427,422,421,422,419,420,417,420,413,419,413,420,407,421,407,422,403,424,402,424,400], 0.115),
            _buildPolyPath(const <double>[353,424,354,424,355,429,360,437,352,435,352,434,344,433], 0.115),
            _buildPolyPath(const <double>[417,424,427,433,419,434,419,435,416,435,416,436,411,438,411,436,413,435,413,433,417,427], 0.115),
          ],
        ),
        BodyMuscleZone(
          id: 'shoulders',
          displayName: 'Shoulders',
          subtitle: 'Posterior Deltoids',
          defaultCategory: 'Shoulders',
          aliases: const ['shoulders', 'shoulder', 'delts', 'rear delts'],
          fillPaths: [
            _buildPolyPath(const <double>[296,221,316,222,316,223,322,224,323,226,326,226,327,228,329,228,329,230,320,238,320,240,312,248,312,250,308,254,306,254,301,260,299,260,298,262,296,262,295,264,293,264,289,268,281,271,280,273,275,275,273,278,271,278,266,284,264,284,264,282,263,282,263,261,264,261,264,255,265,255,265,251,266,251,266,248,268,246,269,241,271,240,272,236,280,228,282,228,283,226,285,226,289,223,296,222], 0.115),
            _buildPolyPath(const <double>[460,221,474,221,474,222,481,223,481,224,485,225,486,227,488,227,489,229,491,229,498,236,498,238,499,238,499,240,504,248,504,252,505,252,505,256,506,256,506,265,507,265,506,284,504,282,502,282,498,277,496,277,492,273,488,272,487,270,483,269,482,267,480,267,479,265,477,265,476,263,471,261,468,257,466,257,458,249,458,247,454,244,454,242,451,240,451,238,442,230,444,227,446,227,452,223,460,222], 0.115),
          ],
        ),
        BodyMuscleZone(
          id: 'lats',
          displayName: 'Upper Back & Lats',
          subtitle: 'Upper Back & V-Taper Lats',
          defaultCategory: 'Back',
          aliases: const ['back', 'lats', 'lat', 'upper back'],
          fillPaths: [
            _buildPolyPath(const <double>[334,231,339,231,339,232,343,233,346,237,348,237,349,240,354,245,356,252,359,256,361,269,362,269,362,289,361,289,361,292,357,298,348,298,348,297,342,296,342,295,335,293,332,290,328,289,327,287,325,287,323,284,321,284,313,276,313,274,310,272,310,270,307,266,308,259,317,250,317,248,320,246,320,244,323,242,323,240], 0.115),
            _buildPolyPath(const <double>[432,231,437,231,437,232,441,233,448,240,448,242,451,244,451,246,454,248,454,250,458,253,458,255,464,261,464,266,463,266,462,270,460,271,460,273,457,275,457,277,454,278,453,281,451,281,448,285,446,285,444,288,442,288,438,292,435,292,431,295,428,295,428,296,425,296,422,298,414,298,412,296,412,294,410,293,410,289,409,289,409,272,410,272,411,261,412,261,414,252,415,252,418,244,420,243,420,241,427,234,429,234], 0.115),
            _buildPolyPath(const <double>[310,284,312,284,313,286,315,286,316,288,318,288,322,292,324,292,330,296,333,296,334,298,337,298,337,299,340,299,340,300,343,300,343,301,346,301,349,303,353,303,353,304,359,306,360,308,362,308,366,312,366,314,368,314,369,318,372,321,372,324,374,326,374,334,373,334,372,340,370,342,370,345,368,346,367,350,365,351,363,356,360,358,360,360,350,370,346,369,345,366,332,354,332,352,324,344,324,342,322,341,322,339,320,338,320,336,318,335,318,333,314,327,314,324,313,324,311,316,310,316,309,306,308,306,308,291,309,291], 0.115),
            _buildPolyPath(const <double>[459,284,461,285,461,288,462,288,462,296,463,297,462,297,462,309,461,309,460,318,459,318,459,321,457,323,457,326,456,326,454,332,452,333,450,339,443,347,443,349,437,354,437,356,429,363,429,365,424,370,421,370,409,357,409,355,407,354,407,352,403,348,403,346,398,338,397,327,398,327,398,324,400,322,400,319,402,318,404,313,413,305,437,298,438,296,441,296,441,295,449,292,450,290,454,289], 0.115),
          ],
        ),
        BodyMuscleZone(
          id: 'triceps',
          displayName: 'Triceps & Arms',
          subtitle: 'Toned Triceps',
          defaultCategory: 'Biceps',
          aliases: const ['triceps', 'tricep', 'biceps', 'arm', 'arms'],
          fillPaths: [
            _buildPolyPath(const <double>[292,273,298,275,299,282,300,282,300,298,299,298,298,308,297,308,297,312,296,312,293,324,292,324,290,331,289,331,288,335,286,336,283,344,280,346,280,348,275,353,275,355,259,371,250,375,250,360,251,360,253,349,254,349,257,341,260,339,260,337,270,327,272,327,272,325,274,325,276,323,276,321,272,322,270,325,268,325,263,330,261,330,257,336,255,336,256,317,257,317,258,308,260,306,262,298,265,295,268,288,276,280,278,280,280,277,282,277,286,274,292,274], 0.115),
            _buildPolyPath(const <double>[477,273,486,275,489,278,491,278,492,280,494,280,502,288,502,290,504,291,504,293,506,294,506,296,508,298,508,301,509,301,509,304,511,307,511,311,512,311,512,315,513,315,513,321,514,321,514,336,506,328,504,328,502,325,500,325,499,323,497,323,494,320,493,320,493,322,508,335,508,337,511,339,511,341,513,342,513,344,516,348,516,352,518,355,518,361,519,361,519,373,518,374,515,374,514,372,512,372,509,368,507,368,502,363,502,361,492,351,492,349,488,345,487,341,485,340,484,336,482,335,482,332,480,331,477,320,475,318,474,310,472,307,471,295,470,295,470,285,471,285,472,276,474,274,477,274], 0.115),
            _buildPolyPath(const <double>[255,305,256,305,256,310,255,310,255,314,254,314,254,322,253,322,253,330,252,330,252,343,251,343,249,351,248,351,246,368,245,368,244,362,243,362,243,355,242,355,242,342,243,342,244,331,246,328,248,318,250,317,250,314,251,314,253,308,255,307], 0.115),
            _buildPolyPath(const <double>[295,325,296,325,295,331,294,331,292,338,291,338,290,342,288,343,286,349,279,356,279,358,276,361,274,361,276,359,276,357,280,354,282,349,285,347,285,345,287,344,287,342,288,342,288,340,289,340,289,338,294,330], 0.115),
            _buildPolyPath(const <double>[476,330,477,330,481,340,483,341,484,345,486,346,486,348,488,349,488,351,492,355,492,357,496,360,496,362,489,356,489,354,487,353,487,351,483,347,483,345,482,345,482,343,481,343,481,341,476,333], 0.115),
            _buildPolyPath(const <double>[514,306,516,307,516,310,518,311,518,314,522,320,525,335,526,335,527,355,526,355,526,363,525,363,524,367,523,367,523,361,522,361,520,347,519,347,518,341,517,341,516,317,515,317,515,312,514,312], 0.115),
          ],
        ),
        BodyMuscleZone(
          id: 'forearms',
          displayName: 'Forearm',
          subtitle: 'Forearm Extensors',
          defaultCategory: 'Forearm',
          aliases: const ['forearm', 'forearms'],
          fillPaths: [
            _buildPolyPath(const <double>[237,363,239,365,239,370,240,370,240,388,239,388,239,393,238,393,236,403,235,403,228,419,226,420,225,424,223,425,223,427,221,428,221,430,219,431,217,436,214,438,214,440,211,442,209,447,206,449,206,451,203,453,203,455,200,457,200,459,196,462,196,464,193,466,193,468,190,470,190,472,184,478,185,473,190,465,190,462,191,462,192,457,194,455,194,452,196,450,196,447,197,447,197,444,198,444,198,441,200,438,200,434,201,434,204,416,205,416,208,404,212,398,212,395,214,394,214,392,216,391,216,389,218,388,220,383,224,380,224,378,229,374,229,372,235,367,235,365], 0.115),
            _buildPolyPath(const <double>[268,371,270,371,270,374,269,374,266,395,265,395,265,399,264,399,262,408,261,408,257,418,252,423,252,425,247,429,247,431,218,460,218,462,212,467,212,469,206,474,206,476,203,478,203,480,197,486,212,454,214,453,219,441,221,440,224,432,226,431,226,429,227,429,231,419,233,418,233,416,234,416,241,400,243,399,244,395,246,394,246,392,248,391,250,386,260,376,262,376,263,374,265,374], 0.115),
            _buildPolyPath(const <double>[530,363,533,364,533,366,538,370,538,372,549,383,549,385,551,386,551,388,555,392,555,394,560,402,561,408,562,408,563,413,564,413,564,418,566,421,568,436,569,436,573,451,575,453,575,456,578,460,578,463,583,471,585,478,578,471,578,469,575,467,575,465,572,463,572,461,568,458,568,456,565,454,563,449,560,447,560,445,554,439,554,437,552,436,552,434,549,432,549,430,545,426,544,422,542,421,541,417,539,416,539,414,535,408,535,405,534,405,533,400,531,398,530,389,529,389], 0.115),
            _buildPolyPath(const <double>[498,369,500,371,502,371,504,374,506,374,507,376,509,376,519,386,519,388,521,389,521,391,525,395,525,397,528,400,528,403,530,404,541,428,543,429,547,439,549,440,549,442,550,442,552,448,554,449,558,459,560,460,560,462,561,462,561,464,562,464,562,466,563,466,563,468,564,468,564,470,565,470,565,472,570,480,571,485,565,479,565,477,562,475,562,473,555,467,555,465,549,460,549,458,519,428,519,426,516,424,516,422,512,418,512,416,508,410,508,407,506,405,506,402,505,402,502,384,501,384,501,378,500,378,500,374,499,374], 0.115),
          ],
        ),
        BodyMuscleZone(
          id: 'glutes',
          displayName: 'Glutes & Hips',
          subtitle: 'Sculpted Glutes & Hips',
          defaultCategory: 'Glutes',
          aliases: const ['glutes', 'glute', 'hips', 'hip', 'butt'],
          fillPaths: [
            _buildPolyPath(const <double>[334,438,352,439,352,440,362,444,364,447,366,447,377,459,377,461,381,467,381,470,382,470,383,481,384,481,383,502,382,502,380,512,377,515,376,519,366,529,364,529,358,533,351,534,351,535,345,535,345,536,336,536,336,535,327,534,327,533,321,531,319,528,317,528,314,525,314,523,311,521,311,519,307,513,305,503,304,503,304,493,303,493,304,480,305,480,305,475,306,475,308,465,309,465,313,455,316,453,316,451,324,443,326,443,327,441,334,439], 0.115),
            _buildPolyPath(const <double>[423,438,437,438,437,439,442,440,446,444,448,444,455,451,457,456,459,457,459,459,462,463,462,466,463,466,463,469,465,472,465,476,466,476,466,481,467,481,467,501,466,501,464,512,463,512,460,520,448,532,440,534,440,535,435,535,435,536,425,536,425,535,416,534,416,533,413,533,413,532,407,530,406,528,404,528,402,525,400,525,400,523,393,516,391,509,390,509,390,506,389,506,389,502,388,502,388,474,389,474,390,467,391,467,394,459,409,444,411,444,417,440,423,439], 0.115),
            _buildPolyPath(const <double>[300,470,301,470,301,474,300,474,300,480,299,480,299,503,300,503,300,508,301,508,301,512,302,512,304,521,305,521,306,526,308,528,308,538,307,538,306,544,304,546,304,549,302,551,302,554,301,554,301,557,300,557,300,560,298,562,298,566,296,569,296,574,295,574,295,579,294,579,294,584,293,584,293,604,292,604,292,600,291,600,291,597,289,594,289,589,287,586,286,576,285,576,285,572,284,572,284,565,283,565,282,524,283,524,283,518,284,518,284,512,285,512,287,500,288,500,290,491,293,487,293,484,294,484], 0.115),
            _buildPolyPath(const <double>[470,471,472,472,472,474,477,482,477,485,478,485,479,490,480,490,481,495,482,495,482,499,484,501,484,506,485,506,487,520,488,520,488,532,489,532,488,561,487,561,486,574,485,574,485,578,484,578,484,583,483,583,479,603,478,603,478,590,477,590,477,582,476,582,474,568,473,568,469,553,467,551,466,545,465,545,463,537,462,537,463,527,464,527,466,519,468,517,468,514,470,511,470,506,471,506,471,500,472,500,472,482,471,482], 0.115),
          ],
        ),
        BodyMuscleZone(
          id: 'hamstrings',
          displayName: 'Thigh',
          subtitle: 'Hamstrings & Posterior Thigh',
          defaultCategory: 'Thigh',
          aliases: const ['thigh', 'thighs', 'hamstrings', 'legs'],
          fillPaths: [
            _buildPolyPath(const <double>[374,538,376,538,376,541,377,541,379,557,380,557,380,588,379,588,377,609,376,609,376,614,375,614,375,621,373,621,373,609,372,609,371,593,370,593,370,587,369,587,367,562,366,562,366,553,365,553,365,546,364,546,365,543,369,542,370,540,372,540], 0.115),
            _buildPolyPath(const <double>[396,538,407,543,406,544,406,555,405,555,405,564,404,564,402,593,401,593,401,602,400,602,400,611,399,611,399,624,398,624,398,619,397,619,397,614,396,614,396,609,395,609,395,604,394,604,393,589,392,589,392,576,391,576,392,554,393,554,393,548,394,548], 0.115),
            _buildPolyPath(const <double>[321,540,333,540,333,541,354,543,358,552,359,552,360,558,361,558,362,573,363,574,362,574,362,588,361,588,360,597,359,597,358,603,356,605,355,611,354,611,343,635,341,636,339,642,337,643,337,645,336,645,336,647,335,647,335,649,334,649,334,651,333,651,333,653,332,653,332,655,327,663,327,666,326,666,324,673,322,675,319,690,318,690,317,682,316,682,314,670,312,667,312,663,310,660,308,648,306,645,306,641,305,641,305,637,304,637,304,633,303,633,303,629,302,629,302,624,301,624,301,619,300,619,300,614,299,614,298,587,299,587,299,580,300,580,301,572,302,572,303,566,306,562,306,559,307,559,308,555,310,554,311,550,313,549,313,547], 0.115),
            _buildPolyPath(const <double>[438,540,450,540,453,542,453,544,455,544,455,546,460,551,460,553,461,553,461,555,462,555,462,557,467,565,470,579,471,579,471,584,472,584,472,610,471,610,470,622,469,622,468,631,467,631,464,647,462,650,460,662,458,665,457,674,455,677,453,689,452,689,450,678,448,676,445,665,444,665,429,633,427,632,427,630,426,630,426,628,425,628,425,626,420,618,420,615,417,611,417,608,414,604,411,589,410,589,410,580,409,580,410,561,411,561,411,557,412,557,415,546,421,542,430,542,430,541,438,541], 0.115),
            _buildPolyPath(const <double>[365,593,367,595,369,622,370,622,370,660,369,660,369,671,368,671,368,679,367,679,365,695,364,695,362,704,360,706,360,709,356,715,354,712,354,709,350,703,350,700,349,700,349,697,347,695,347,691,346,691,346,688,344,685,343,674,342,674,342,655,343,655,345,641,346,641,347,636,352,628,352,625,353,625,353,623,354,623,354,621,355,621,355,619,360,611,361,605,362,605,363,600,364,600], 0.115),
            _buildPolyPath(const <double>[406,592,407,592,407,596,408,596,412,611,413,611,413,613,418,621,418,624,419,624,419,626,424,634,424,637,426,639,428,650,429,650,429,659,430,659,428,683,426,686,424,697,422,699,421,705,420,705,416,715,414,714,413,709,412,709,410,702,409,702,409,699,408,699,406,686,405,686,405,680,404,680,404,672,403,672,402,627,403,627,403,613,404,613,404,604,405,604], 0.115),
          ],
        ),
        BodyMuscleZone(
          id: 'calves',
          displayName: 'Calf',
          subtitle: 'Gastrocnemius & Soleus',
          defaultCategory: 'Calf',
          aliases: const ['calf', 'calves'],
          fillPaths: [
            _buildPolyPath(const <double>[326,713,328,713,329,718,331,720,331,723,332,723,332,726,334,729,334,733,335,733,336,742,337,742,338,758,339,758,339,789,338,789,337,801,336,801,336,805,335,805,332,817,331,817,328,825,326,826,325,830,321,834,317,834,312,827,312,824,310,822,310,819,308,817,308,813,306,810,305,802,304,802,303,772,304,772,304,765,305,765,306,757,307,757,311,742,312,742,314,735,315,735,315,733,316,733,316,731,317,731,317,729,318,729,318,727,319,727,319,725,320,725,320,723,321,723,321,721], 0.115),
            _buildPolyPath(const <double>[344,714,346,714,346,716,348,717,348,719,349,719,350,723,352,724,352,726,356,732,356,735,358,736,358,739,360,741,361,747,363,749,363,752,364,752,364,755,366,758,368,772,369,772,369,780,370,780,370,790,369,790,369,800,368,800,367,811,366,811,366,815,365,815,363,824,362,824,361,829,358,832,358,834,355,834,349,825,349,822,348,822,346,814,345,814,344,803,343,803,344,773,343,773,341,733,342,733,342,723,343,723], 0.115),
            _buildPolyPath(const <double>[426,714,428,716,429,729,430,729,430,747,429,747,428,774,427,774,428,801,427,801,426,814,425,814,424,820,422,822,422,825,421,825,420,829,418,830,418,832,416,834,413,834,413,832,411,831,410,826,408,824,405,810,404,810,404,806,403,806,402,787,401,787,402,773,403,773,403,768,404,768,406,756,407,756,407,753,409,751,412,740,415,736,415,733,416,733,421,721,423,720,423,718,425,717], 0.115),
            _buildPolyPath(const <double>[443,713,445,713,446,716,448,717,448,719,450,720,450,722,455,730,455,733,458,737,458,740,460,742,460,745,461,745,463,753,464,753,464,757,465,757,465,761,466,761,466,765,467,765,467,772,468,772,467,801,466,801,466,805,465,805,462,819,461,819,460,824,459,824,459,826,454,834,450,834,445,829,444,825,442,824,440,817,438,815,437,809,436,809,436,805,434,802,434,796,433,796,433,790,432,790,433,750,434,750,436,733,437,733,438,726,439,726,439,723,440,723,440,720,442,718], 0.115),
            _buildPolyPath(const <double>[339,811,341,813,341,816,342,816,344,825,347,829,347,832,354,843,352,857,351,857,350,871,349,871,348,887,347,887,343,932,341,930,341,925,340,925,336,900,335,900,335,896,334,896,334,891,333,891,331,878,330,878,330,874,329,874,329,870,328,870,328,866,327,866,327,862,326,862,326,858,325,858,325,854,324,854,324,850,323,850,323,846,322,846,322,842,325,840,328,833,330,832], 0.115),
            _buildPolyPath(const <double>[431,810,433,812,433,815,436,819,436,822,437,822,442,834,444,835,445,839,448,841,449,844,448,844,448,848,447,848,447,852,446,852,446,856,445,856,445,861,443,864,443,869,442,869,442,873,441,873,441,877,440,877,440,881,439,881,439,885,438,885,438,890,437,890,436,899,435,899,435,903,434,903,434,907,433,907,429,932,427,932,424,892,423,892,422,874,421,874,421,866,420,866,417,842,419,841,420,837,423,834,423,831,424,831,426,824,428,822], 0.115),
          ],
        ),
      ],
    );
  }

}
