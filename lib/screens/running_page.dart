import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../data/map_tile_config.dart';
import '../data/run_tracking_service.dart';
import '../models/workout_models.dart';
import '../state/workout_state.dart';
import '../widgets/anchored_popup.dart';
import '../widgets/animated_entrance.dart';
import '../widgets/body_profile_dialog.dart';
import '../widgets/bouncing_widget.dart';
import '../widgets/frosted_surface.dart';
import '../widgets/high_craft_transitions.dart';
import '../widgets/live_pulse_dot.dart';
import '../widgets/profile_avatar_button.dart';
import '../widgets/route_preview_canvas.dart';
import '../data/gemini_workout_agent.dart';
import '../widgets/running_shoe_icon.dart';
import 'ai_workout_agent_sheet.dart';

class RunningPage extends StatefulWidget {
  final WorkoutState appState;
  final ValueChanged<bool>? onMapTouchActiveChanged;
  final ValueListenable<bool>? isActiveListenable;

  const RunningPage({
    super.key,
    required this.appState,
    this.onMapTouchActiveChanged,
    this.isActiveListenable,
  });

  @override
  State<RunningPage> createState() => _RunningPageState();
}

class _RunningPageState extends State<RunningPage>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  final MapController _mapController = MapController();
  AnimationController? _mapMoveController;
  CurvedAnimation? _mapMoveCurve;
  VoidCallback? _mapMoveListener;
  NetworkTileProvider? _activeTileProvider;
  String? _tileProviderKey;
  String? _lastClampedProviderId;
  StreamSubscription<RunTrackingSnapshot>? _eventSub;

  // Granular ValueNotifiers prevent rebuilding the whole page/map every second
  final ValueNotifier<RunTrackingSnapshot?> _snapshotNotifier = ValueNotifier(null);
  final ValueNotifier<List<RunPoint>> _routePointsNotifier = ValueNotifier(const []);
  final ValueNotifier<LatLng?> _locationNotifier = ValueNotifier(null);
  final ValueNotifier<double?> _accuracyNotifier = ValueNotifier(null);
  final ValueNotifier<bool> _followUserNotifier = ValueNotifier(true);
  final ValueNotifier<bool> _fallbackActiveNotifier = ValueNotifier(true);

  final GlobalKey _mapToggleKey = GlobalKey();
  final GlobalKey _distanceButtonKey = GlobalKey();
  final BackdropKey _hudBackdropKey = BackdropKey();

  bool _hasHandledStop = false;
  String? _lastSavedStopKey;
  int _safeMoveRetryCount = 0;
  final List<LatLng> _cachedRouteLatLngs = <LatLng>[];
  static const int _maxSafeMoveRetries = 3;

  static bool _isValidCoord(double? lat, double? lng) =>
      lat != null &&
      lng != null &&
      lat.isFinite &&
      lng.isFinite &&
      lat >= -90.0 &&
      lat <= 90.0 &&
      lng >= -180.0 &&
      lng <= 180.0;

  static double _wrapLongitude(double lng) =>
      ((lng + 180.0) % 360.0 + 360.0) % 360.0 - 180.0;

  static const LatLng _defaultCenter = LatLng(37.7749, -122.4194);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _eventSub = RunTrackingService.events.listen(_handleSnapshot);
    _syncFromNative();
  }

  @override
  void dispose() {
    widget.onMapTouchActiveChanged?.call(false);
    WidgetsBinding.instance.removeObserver(this);
    _eventSub?.cancel();
    _snapshotNotifier.dispose();
    _routePointsNotifier.dispose();
    _locationNotifier.dispose();
    _accuracyNotifier.dispose();
    _followUserNotifier.dispose();
    _fallbackActiveNotifier.dispose();
    _stopMapAnimation();
    _mapMoveController?.dispose();
    _mapController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncFromNative();
    }
  }

  Future<void> _syncFromNative() async {
    final snapshot = await RunTrackingService.getActiveRunState();
    if (!mounted) return;

    if (snapshot != null) {
      _handleSnapshot(snapshot);
    }

    if (widget.appState.runLocationEnabled &&
        await RunTrackingService.hasLocationPermission()) {
      if (!mounted) return;
      final fix = await RunTrackingService.getCurrentFix();
      if (mounted && fix != null && _isValidCoord(fix.lat, fix.lng)) {
        final pos = LatLng(fix.lat, fix.lng);
        _locationNotifier.value = pos;
        _accuracyNotifier.value = fix.accuracy;
        if (_followUserNotifier.value &&
            widget.appState.runMapEnabled &&
            widget.appState.runMapConsentAccepted) {
          _safeMoveMap(pos, 16.0);
        }
      }
    }
  }

  void _handleSnapshot(RunTrackingSnapshot snapshot) {
    if (!mounted) return;

    if (snapshot.status == 'stopped') {
      final String stopKey = '${snapshot.startEpochMs}_${snapshot.elapsedSeconds}';
      if (!_hasHandledStop || _lastSavedStopKey != stopKey) {
        _hasHandledStop = true;
        _lastSavedStopKey = stopKey;
        _saveCompletedRun(snapshot);
      }
      RunTrackingService.clearLastSnapshot();
      _snapshotNotifier.value = null;
      _cachedRouteLatLngs.clear();
      _routePointsNotifier.value = const [];
      return;
    }

    _hasHandledStop = false;
    _snapshotNotifier.value = snapshot;

    if (snapshot.isIncremental) {
      if (snapshot.routePoints.isNotEmpty) {
        final updated = List<RunPoint>.from(_routePointsNotifier.value);
        for (final p in snapshot.routePoints) {
          if (_isValidCoord(p.lat, p.lng)) {
            updated.add(p);
            _cachedRouteLatLngs.add(LatLng(p.lat, p.lng));
          }
        }
        _routePointsNotifier.value = updated;
      }
    } else if (snapshot.routePoints.length != _routePointsNotifier.value.length) {
      final valid = snapshot.routePoints
          .where((p) => _isValidCoord(p.lat, p.lng))
          .toList();
      _cachedRouteLatLngs
        ..clear()
        ..addAll(valid.map((p) => LatLng(p.lat, p.lng)));
      _routePointsNotifier.value = valid;
    }

    if (_isValidCoord(snapshot.currentLat, snapshot.currentLng)) {
      final pos = LatLng(snapshot.currentLat!, snapshot.currentLng!);
      _locationNotifier.value = pos;
      _accuracyNotifier.value = snapshot.accuracyMeters;

      if (_followUserNotifier.value &&
          widget.appState.runMapEnabled &&
          widget.appState.runMapConsentAccepted) {
        _safeMoveMap(pos, 16.5);
      }
    }
  }

  void _stopMapAnimation() {
    if (_mapMoveListener != null && _mapMoveController != null) {
      _mapMoveController!.removeListener(_mapMoveListener!);
      _mapMoveListener = null;
    }
    _mapMoveController?.stop();
    _mapMoveCurve?.dispose();
    _mapMoveCurve = null;
  }

  void _safeMoveMap(
    LatLng target,
    double zoom, {
    bool animate = true,
    Duration duration = const Duration(milliseconds: 520),
  }) {
    if (!mounted) return;
    final double clampedZoom = MapTileConfig.clampZoom(
      widget.appState.runMapProvider,
      zoom,
    );
    if (!animate) {
      _stopMapAnimation();
      try {
        _mapController.move(target, clampedZoom);
      } catch (_) {}
      return;
    }

    late final LatLng startCenter;
    late final double startZoom;
    try {
      final camera = _mapController.camera;
      startCenter = camera.center;
      startZoom = camera.zoom;
      _safeMoveRetryCount = 0;
    } catch (_) {
      if (_safeMoveRetryCount >= _maxSafeMoveRetries) {
        _safeMoveRetryCount = 0;
        return;
      }
      _safeMoveRetryCount++;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            !widget.appState.runMapEnabled ||
            !widget.appState.runMapConsentAccepted) {
          _safeMoveRetryCount = 0;
          return;
        }
        _safeMoveMap(target, clampedZoom, animate: true, duration: duration);
      });
      return;
    }

    final double distanceMeters = const Distance().as(
      LengthUnit.Meter,
      startCenter,
      target,
    );
    if (distanceMeters < 0.5 && (startZoom - clampedZoom).abs() < 0.02) {
      return;
    }

    // For very large jumps (e.g. from default city fallback to user's region),
    // start near the target slightly zoomed out so the camera still eases smoothly in
    // rather than streaking blank tiles across continents.
    final providerOpt = MapTileConfig.getOption(widget.appState.runMapProvider);
    LatLng animStartCenter = startCenter;
    double animStartZoom = startZoom;
    if (distanceMeters > 50000) {
      animStartCenter = LatLng(
        (target.latitude + 0.008).clamp(-85.0, 85.0).toDouble(),
        _wrapLongitude(target.longitude - 0.008),
      );
      animStartZoom = (clampedZoom - 2.0)
          .clamp(providerOpt.minZoom, providerOpt.maxZoom)
          .toDouble();
      try {
        _mapController.move(animStartCenter, animStartZoom);
      } catch (_) {}
    }

    _stopMapAnimation();
    final AnimationController controller = _mapMoveController ??=
        AnimationController(vsync: this, duration: duration);
    controller.duration = duration;

    final CurvedAnimation curved = CurvedAnimation(
      parent: controller,
      curve: Curves.easeInOutCubic,
    );
    _mapMoveCurve = curved;

    final Tween<double> latTween =
        Tween<double>(begin: animStartCenter.latitude, end: target.latitude);
    final Tween<double> lngTween =
        Tween<double>(begin: animStartCenter.longitude, end: target.longitude);
    final Tween<double> zoomTween =
        Tween<double>(begin: animStartZoom, end: clampedZoom);

    void tick() {
      if (!mounted) return;
      try {
        _mapController.move(
          LatLng(latTween.evaluate(curved), lngTween.evaluate(curved)),
          zoomTween.evaluate(curved),
        );
      } catch (_) {}
    }

    _mapMoveListener = tick;
    controller.addListener(tick);
    controller.forward(from: 0.0).whenComplete(() {
      if (_mapMoveListener == tick) {
        controller.removeListener(tick);
        _mapMoveListener = null;
        _mapMoveCurve?.dispose();
        _mapMoveCurve = null;
      }
    });
  }

  Future<void> _saveCompletedRun(RunTrackingSnapshot snapshot) async {
    if (snapshot.elapsedSeconds < 2 && snapshot.distanceMeters < 5) {
      if (mounted) {
        CraftToast.show(
          context,
          message: 'Run discarded (too short)',
          isSuccess: false,
        );
      }
      return;
    }

    final DateTime startTime = snapshot.startEpochMs > 0
        ? DateTime.fromMillisecondsSinceEpoch(snapshot.startEpochMs)
        : DateTime.now().subtract(Duration(seconds: snapshot.elapsedSeconds));
    final DateTime endTime = DateTime.now();
    // Never invent fake calories when Location is off or user barely moved
    final int calories = (snapshot.useLocation && snapshot.distanceMeters >= 5.0)
        ? snapshot.calories
        : 0;

    final int hour = startTime.hour;
    final String defaultTitle = hour < 12
        ? 'Morning Run'
        : (hour < 17 ? 'Afternoon Run' : 'Evening Run');

    final List<RunPoint> points = snapshot.routePoints.isNotEmpty
        ? snapshot.routePoints
        : _routePointsNotifier.value;

    final RunSession session = RunSession(
      id: startTime.millisecondsSinceEpoch.toString(),
      title: defaultTitle,
      startTime: startTime,
      endTime: endTime,
      durationSeconds: snapshot.elapsedSeconds,
      distanceMeters: snapshot.distanceMeters,
      calories: calories,
      usedGps: snapshot.useLocation && points.isNotEmpty,
      routePoints: points,
      locationLabel: snapshot.useLocation ? 'Outdoor GPS Run' : 'Timer Run',
    );

    widget.appState.addRunSession(session);
    HapticFeedback.heavyImpact();

    if (mounted) {
      _showRunCompletedDialog(session);
    }
  }

  Future<void> _toggleLocationService() async {
    HapticFeedback.selectionClick();
    final bool currentlyEnabled = widget.appState.runLocationEnabled;

    if (currentlyEnabled) {
      widget.appState.setRunLocationEnabled(false);
      await RunTrackingService.setRunLocationEnabled(false);
      return;
    }

    final bool granted = await RunTrackingService.requestLocationPermission();
    if (!mounted) return;

    if (!granted) {
      CraftToast.show(
        context,
        message: 'Location permission denied. You can still run in Timer Mode without GPS.',
        isSuccess: false,
        duration: const Duration(milliseconds: 2800),
      );
      return;
    }

    final bool gpsOn = await RunTrackingService.isLocationServiceEnabled();
    if (!mounted) return;

    widget.appState.setRunLocationEnabled(true);
    await RunTrackingService.setRunLocationEnabled(true);
    if (!mounted) return;

    if (!gpsOn) {
      CraftToast.show(
        context,
        message: 'Enable device GPS/Location for route tracking.',
        isSuccess: false,
      );
    }

    final fix = await RunTrackingService.getCurrentFix();
    if (mounted && fix != null) {
      final pos = LatLng(fix.lat, fix.lng);
      _locationNotifier.value = pos;
      _accuracyNotifier.value = fix.accuracy;
      _followUserNotifier.value = true;
      if (widget.appState.runMapEnabled) {
        _safeMoveMap(pos, 16.5);
      }
    }
  }

  Future<void> _toggleMap() async {
    HapticFeedback.selectionClick();
    if (widget.appState.runMapEnabled) {
      widget.appState.setRunMapEnabled(false);
      return;
    }

    if (!widget.appState.runMapConsentAccepted) {
      final bool? accepted = await _showMapDataWarningDialog(
        anchorContext: _mapToggleKey.currentContext,
      );
      if (accepted != true || !mounted) return;
      widget.appState.setRunMapConsent(true, enableMap: true);
    } else {
      widget.appState.setRunMapEnabled(true);
    }

    if (widget.appState.runMapProvider == 'carto' &&
        widget.appState.runCartoApiKey.isEmpty) {
      _showMapSettingsDialog(anchorContext: _mapToggleKey.currentContext);
      return;
    }

    final pos = _locationNotifier.value;
    if (pos != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _safeMoveMap(pos, 16.0);
      });
    }
  }

  Future<bool?> _showMapDataWarningDialog({BuildContext? anchorContext}) {
    final bool isDark = widget.appState.isDarkMode;
    final bool useMaterialYou = widget.appState.useMaterialYou;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isPremiumBlack =
        !useMaterialYou && widget.appState.themePresetId == 'default_black';

    final Color dialogBg = isPremiumBlack
        ? (isDark ? const Color(0xFF141416) : Colors.white)
        : scheme.surfaceContainerHigh;
    final Color textColor = isPremiumBlack
        ? (isDark ? Colors.white : Colors.black)
        : scheme.onSurface;
    final Color subTextColor = isPremiumBlack
        ? (isDark ? Colors.grey.shade400 : Colors.grey.shade600)
        : scheme.onSurfaceVariant;
    final Color primaryColor = isPremiumBlack
        ? (isDark ? Colors.white : Colors.black)
        : scheme.primary;
    final Color onPrimary = isPremiumBlack
        ? (isDark ? Colors.black : Colors.white)
        : scheme.onPrimary;

    return showAnchoredGeneralDialog<bool>(
      context: context,
      anchorContext: anchorContext,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: dialogBg,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: PopupStaggerItem(
            index: 0,
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: primaryColor.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.map_outlined, color: primaryColor, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Live Map & Data Notice',
                    style: TextStyle(
                      color: textColor,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PopupStaggerItem(
                index: 1,
                child: Text(
                  'Enabling the live map downloads map tiles over your internet connection and will use mobile data or Wi-Fi.',
                  style: TextStyle(color: textColor, fontSize: 14, height: 1.45),
                ),
              ),
              const SizedBox(height: 12),
              PopupStaggerItem(
                index: 2,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: primaryColor.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.verified_user_outlined, color: primaryColor, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'No tracking: Your GPS location and run routes stay 100% locally on your device and are never uploaded or shared.',
                          style: TextStyle(color: subTextColor, fontSize: 13, height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          actions: [
            BouncingWidget(
              onTap: () => Navigator.pop(dialogContext, false),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Text('Keep Map Off', style: TextStyle(color: subTextColor)),
              ),
            ),
            BouncingWidget(
              onTap: () => Navigator.pop(dialogContext, true),
              child: Container(
                decoration: BoxDecoration(
                  color: primaryColor,
                  borderRadius: BorderRadius.circular(20),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                child: Text(
                  'Enable Map',
                  style: TextStyle(color: onPrimary, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  String _formatGoalAmount(double value) {
    if ((value - value.roundToDouble()).abs() < 0.01) {
      return value.round().toString();
    }
    final double tenths = value * 10.0;
    if ((tenths - tenths.roundToDouble()).abs() < 0.05) {
      return value.toStringAsFixed(1);
    }
    return value.toStringAsFixed(2);
  }

  Future<void> _pushActiveConfigIfRunning() async {
    if (_snapshotNotifier.value?.isRunning != true || !mounted) return;
    final double targetMeters = widget.appState.runTargetDistanceKm > 0
        ? widget.appState.runTargetDistanceKm * 1000.0
        : 0.0;
    await RunTrackingService.updateRunConfig(
      useMiles: widget.appState.runUseMiles,
      targetDistanceMeters: targetMeters,
      weightKg: widget.appState.effectiveWeightKg,
      heightCm: widget.appState.effectiveHeightCm,
      age: widget.appState.effectiveAge,
      sex: widget.appState.profileSex,
      progressColorArgb: widget.appState.resolveLiveIndicatorColor(context).toARGB32(),
    );
  }

  Future<void> _showMapSettingsDialog({BuildContext? anchorContext}) async {
    final bool isDark = widget.appState.isDarkMode;
    final bool useMaterialYou = widget.appState.useMaterialYou;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isPremiumBlack =
        !useMaterialYou && widget.appState.themePresetId == 'default_black';

    final Color dialogBg = isPremiumBlack
        ? (isDark ? const Color(0xFF141416) : Colors.white)
        : scheme.surfaceContainerHigh;
    final Color cardBg = isPremiumBlack
        ? (isDark ? const Color(0xFF1E1E22) : const Color(0xFFF4F4F6))
        : scheme.surfaceContainer;
    final Color textColor = isPremiumBlack
        ? (isDark ? Colors.white : Colors.black)
        : scheme.onSurface;
    final Color subTextColor = isPremiumBlack
        ? (isDark ? Colors.grey.shade400 : Colors.grey.shade600)
        : scheme.onSurfaceVariant;
    final Color accent = isPremiumBlack
        ? (isDark ? Colors.white : Colors.black)
        : scheme.primary;
    final Color onAccent = isPremiumBlack
        ? (isDark ? Colors.black : Colors.white)
        : scheme.onPrimary;

    await showAnchoredGeneralDialog<void>(
      context: context,
      anchorContext: anchorContext,
      builder: (_) => _MapSettingsDialog(
        appState: widget.appState,
        isDark: isDark,
        dialogBg: dialogBg,
        cardBg: cardBg,
        textColor: textColor,
        subTextColor: subTextColor,
        accent: accent,
        onAccent: onAccent,
        onRequestConsentDialog: () => _showMapDataWarningDialog(
          anchorContext: _mapToggleKey.currentContext,
        ),
      ),
    );
  }

  /// Renders the tile provider's legally required attribution cleanly above the bottom HUD.
  Widget _buildMapAttributionPill({
    required MapProviderOption providerOpt,
    required bool isDark,
    required double bottomSafe,
  }) {
    return RepaintBoundary(
      child: Align(
        alignment: Alignment.bottomLeft,
        child: IgnorePointer(
          child: Padding(
            padding: EdgeInsets.only(
              left: 20,
              bottom: bottomSafe + 248,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: (isDark ? Colors.black : Colors.white)
                    .withValues(alpha: 0.62),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                providerOpt.attribution,
                style: TextStyle(
                  color: isDark ? Colors.white70 : Colors.black87,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showDistanceAndUnitsDialog({BuildContext? anchorContext}) async {
    final bool isDark = widget.appState.isDarkMode;
    final bool useMaterialYou = widget.appState.useMaterialYou;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isPremiumBlack =
        !useMaterialYou && widget.appState.themePresetId == 'default_black';

    final Color dialogBg = isPremiumBlack
        ? (isDark ? const Color(0xFF141416) : Colors.white)
        : scheme.surfaceContainerHigh;
    final Color cardBg = isPremiumBlack
        ? (isDark ? const Color(0xFF1E1E22) : const Color(0xFFF4F4F6))
        : scheme.surfaceContainer;
    final Color textColor = isPremiumBlack
        ? (isDark ? Colors.white : Colors.black)
        : scheme.onSurface;
    final Color subTextColor = isPremiumBlack
        ? (isDark ? Colors.grey.shade400 : Colors.grey.shade600)
        : scheme.onSurfaceVariant;
    final Color accent = isPremiumBlack
        ? (isDark ? Colors.white : Colors.black)
        : scheme.primary;
    final Color onAccent = isPremiumBlack
        ? (isDark ? Colors.black : Colors.white)
        : scheme.onPrimary;

    await showAnchoredGeneralDialog<void>(
      context: context,
      anchorContext: anchorContext,
      builder: (_) => _DistanceGoalDialog(
        appState: widget.appState,
        dialogBg: dialogBg,
        cardBg: cardBg,
        textColor: textColor,
        subTextColor: subTextColor,
        accent: accent,
        onAccent: onAccent,
        formatGoalAmount: _formatGoalAmount,
        onConfigUpdated: _pushActiveConfigIfRunning,
      ),
    );
  }

  Future<void> _startRun() async {
    HapticFeedback.heavyImpact();
    await RunTrackingService.requestNotificationPermission();

    bool useLocation = widget.appState.runLocationEnabled;
    if (useLocation) {
      final hasPerm = await RunTrackingService.hasLocationPermission();
      if (!hasPerm) {
        useLocation = false;
        widget.appState.setRunLocationEnabled(false);
      }
    }

    final double targetMeters = widget.appState.runTargetDistanceKm > 0
        ? widget.appState.runTargetDistanceKm * 1000.0
        : 0.0;
    final int progressColorArgb = mounted
        ? widget.appState.resolveLiveIndicatorColor(context).toARGB32()
        : 0xFFFFFFFF;

    await RunTrackingService.startRun(
      useLocation: useLocation,
      useMiles: widget.appState.runUseMiles,
      targetDistanceMeters: targetMeters,
      weightKg: widget.appState.effectiveWeightKg,
      heightCm: widget.appState.effectiveHeightCm,
      age: widget.appState.effectiveAge,
      sex: widget.appState.profileSex,
      progressColorArgb: progressColorArgb,
    );
  }

  Future<void> _togglePauseResume() async {
    HapticFeedback.mediumImpact();
    if (_snapshotNotifier.value?.isPaused == true) {
      await RunTrackingService.resumeRun();
    } else {
      await RunTrackingService.pauseRun();
    }
  }

  Future<void> _finishRun() async {
    HapticFeedback.heavyImpact();
    await RunTrackingService.stopRun();
  }

  void _showRunCompletedDialog(RunSession session) {
    final bool isDark = widget.appState.isDarkMode;
    final bool useMaterialYou = widget.appState.useMaterialYou;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isPremiumBlack =
        !useMaterialYou && widget.appState.themePresetId == 'default_black';

    final Color dialogBg = isPremiumBlack
        ? (isDark ? const Color(0xFF141416) : Colors.white)
        : scheme.surfaceContainerHigh;
    final Color textColor = isPremiumBlack
        ? (isDark ? Colors.white : Colors.black)
        : scheme.onSurface;
    final Color subTextColor = isPremiumBlack
        ? (isDark ? Colors.grey.shade400 : Colors.grey.shade600)
        : scheme.onSurfaceVariant;
    final Color accent = isPremiumBlack
        ? (isDark ? Colors.white : Colors.black)
        : scheme.primary;
    final bool inMiles = widget.appState.runUseMiles;

    showAnchoredGeneralDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: dialogBg,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: PopupStaggerItem(
            index: 0,
            child: Row(
              children: [
                CraftParticleBurst(
                  burstCount: (widget.appState.runTargetDistanceKm > 0 &&
                          session.distanceMeters >=
                              widget.appState.runTargetDistanceKm * 1000.0)
                      ? 1
                      : 0,
                  burstOnMount: true,
                  accentColor: accent,
                  radius: 28,
                  child: Icon(Icons.emoji_events_rounded, color: accent, size: 26),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: CraftTextReveal(
                    title: Text(
                      'Run Saved to Progress',
                      style: TextStyle(color: textColor, fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (session.routePoints.length >= 2) ...[
                PopupStaggerItem(
                  index: 1,
                  child: Container(
                    height: 120,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.black : const Color(0xFFF2F2F7),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: RoutePreviewCanvas(
                        points: session.routePoints,
                        routeColor: accent,
                        gridColor: isDark
                            ? Colors.white.withValues(alpha: 0.05)
                            : Colors.black.withValues(alpha: 0.05),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              PopupStaggerItem(
                index: 2,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _summaryStat('Time', session.formattedDuration(), textColor, subTextColor),
                    _summaryStat(
                      'Distance',
                      session.usedGps ? session.formattedDistance(inMiles: inMiles) : 'Timer',
                      textColor,
                      subTextColor,
                    ),
                    _summaryStat(
                      session.usedGps ? 'Calories' : 'Mode',
                      session.usedGps ? '${session.calories} kcal' : 'No GPS',
                      textColor,
                      subTextColor,
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            BouncingWidget(
              onTap: () => Navigator.pop(dialogContext),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Text('Done', style: TextStyle(color: accent, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _summaryStat(String label, String value, Color textColor, Color subTextColor) {
    return Column(
      children: [
        Text(value, style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(color: subTextColor, fontSize: 12)),
      ],
    );
  }

  String _formatClock(int totalSeconds) {
    final h = totalSeconds ~/ 3600;
    final m = (totalSeconds % 3600) ~/ 60;
    final s = totalSeconds % 60;
    if (h > 0) {
      return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  String _formatPace(int elapsedSec, double distMeters, bool inMiles) {
    final unitDiv = inMiles ? 1609.344 : 1000.0;
    final unit = inMiles ? 'mi' : 'km';
    final dist = distMeters / unitDiv;
    if (dist < 0.02 || elapsedSec <= 0) return '--:-- /$unit';
    final secPerUnit = (elapsedSec / dist).round().clamp(0, 5999);
    final mins = secPerUnit ~/ 60;
    final secs = secPerUnit % 60;
    return '$mins:${secs.toString().padLeft(2, '0')} /$unit';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, _) {
        final bool isDark = widget.appState.isDarkMode;
        final bool useMaterialYou = widget.appState.useMaterialYou;
        final ColorScheme scheme = Theme.of(context).colorScheme;
        final bool isPremiumBlack =
            !useMaterialYou && widget.appState.themePresetId == 'default_black';

        final Color bgColor = isPremiumBlack
            ? (isDark ? Colors.black : const Color(0xFFF2F2F7))
            : scheme.surface;
        final Color textColor = isPremiumBlack
            ? (isDark ? Colors.white : Colors.black)
            : scheme.onSurface;
        final Color subTextColor = isPremiumBlack
            ? (isDark ? Colors.grey.shade400 : Colors.grey.shade600)
            : scheme.onSurfaceVariant;
        // High-alpha solid/translucent surfaces avoid multi-layer GPU BackdropFilter lag over FlutterMap
        final Color hudBg = useMaterialYou
            ? scheme.surfaceContainerHigh.withValues(alpha: isDark ? 0.94 : 0.96)
            : (isDark ? const Color(0xEC16161A) : const Color(0xF5FFFFFF));
        final Color topBtnBg = !isPremiumBlack
            ? scheme.surfaceContainerHigh
            : (isDark ? const Color(0xFF1C1C1E) : Colors.white);
        final Color runAccent = isPremiumBlack
            ? (isDark ? Colors.white : Colors.black)
            : scheme.primary;
        final Color onRunAccent = isPremiumBlack
            ? (isDark ? Colors.black : Colors.white)
            : scheme.onPrimary;
        final Color liveColor = widget.appState.resolveLiveIndicatorColor(context);

        final bool inMiles = widget.appState.runUseMiles;
        final bool mapEnabled =
            widget.appState.runMapEnabled && widget.appState.runMapConsentAccepted;
        if (!mapEnabled) {
          _tileProviderKey = null;
          _activeTileProvider = null;
        }
        final bool gpsEnabled = widget.appState.runLocationEnabled;
        final String providerId = widget.appState.runMapProvider;
        final String cartoKey = widget.appState.runCartoApiKey;
        final String mapColorId = widget.appState.runMapColorId;
        final int customMapColorValue = widget.appState.runMapCustomColorValue;
        final double targetKm = widget.appState.runTargetDistanceKm;
        final providerOption = MapTileConfig.getOption(providerId);
        final mapColorOption = MapTileConfig.getColorOption(mapColorId);

        final double topSafe = MediaQuery.of(context).padding.top;
        final double bottomSafe = MediaQuery.of(context).padding.bottom;

        final bool frostedEnabled = widget.appState.frostedBlurEnabled;
        final double blurIntensity = widget.appState.blurIntensity;

        return Scaffold(
          backgroundColor: bgColor,
          body: BackdropGroup(
            backdropKey: _hudBackdropKey,
            child: Stack(
            fit: StackFit.expand,
            children: [
              // 1. FULL-BLEED MAP OR ZERO-DATA ROUTE CANVAS
              Positioned.fill(
                child: mapEnabled
                    ? _buildLiveMap(
                        isDark: isDark,
                        runAccent: runAccent,
                        liveColor: liveColor,
                        providerId: providerId,
                        cartoApiKey: cartoKey,
                        mapColorId: mapColorId,
                        customMapColorValue: customMapColorValue,
                        inMiles: inMiles,
                      )
                    : _buildOfflineCanvas(
                        isDark: isDark,
                        runAccent: runAccent,
                        liveColor: liveColor,
                        textColor: textColor,
                        subTextColor: subTextColor,
                        hudBg: hudBg,
                        gpsEnabled: gpsEnabled,
                      ),
              ),

              // Top & bottom subtle gradient vignettes
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: topSafe + 135,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          bgColor.withValues(alpha: 0.90),
                          bgColor.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: bottomSafe + 250,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          bgColor.withValues(alpha: 0.92),
                          bgColor.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // 2. CLEAN CONSISTENT TOP HEADER + WORKOUT-MATCHED 40x40 ACTION CIRCLES
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Padding(
                  padding: EdgeInsets.only(
                    top: topSafe + 25,
                    left: 20,
                    right: 20,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: 44,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    'My Running',
                                    style: TextStyle(
                                      fontFamily: 'WorkoutFont',
                                      color: textColor,
                                      fontSize: 30,
                                      height: 1.0,
                                    ),
                                    maxLines: 1,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (widget.appState.aiAgentEnabled) ...[
                              BouncingWidget(
                                onTap: () {
                                  FocusManager.instance.primaryFocus?.unfocus();
                                  Navigator.push(
                                    context,
                                    buildSlidePageRoute(
                                      builder: (_) => AiWorkoutAgentPage(
                                        appState: widget.appState,
                                        mode: AiAgentMode.running,
                                      ),
                                    ),
                                  );
                                },
                                child: SizedBox(
                                  width: 34,
                                  height: 40,
                                  child: Icon(
                                    Icons.auto_awesome_rounded,
                                    color: textColor,
                                    size: 21,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                            ],
                            // Distance goal & units button (40x40, replaces extra map edit button)
                            BouncingWidget(
                              key: _distanceButtonKey,
                              pressedScale: 0.80,
                              releaseOvershoot: 1.14,
                              onTap: () => _showDistanceAndUnitsDialog(
                                anchorContext: _distanceButtonKey.currentContext,
                              ),
                              child: AnimatedScale(
                                scale: targetKm > 0 ? 1.06 : 1.0,
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeOutBack,
                                child: AppFrostedSurface(
                                  enabled: frostedEnabled && targetKm <= 0,
                                  intensity: blurIntensity,
                                  baseColor: targetKm > 0 ? runAccent : topBtnBg,
                                  isDark: isDark,
                                  width: 38,
                                  height: 38,
                                  shape: BoxShape.circle,
                                  backdropKey: _hudBackdropKey,
                                  border: frostedEnabled && targetKm <= 0
                                      ? Border.all(
                                          color: (isDark ? Colors.white : Colors.black).withValues(alpha: isDark ? 0.12 : 0.08),
                                          width: 0.7,
                                        )
                                      : null,
                                  boxShadow: targetKm > 0
                                      ? [
                                          BoxShadow(
                                            color: runAccent.withValues(alpha: 0.28),
                                            blurRadius: 10,
                                          ),
                                        ]
                                      : [],
                                  child: AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 200),
                                    transitionBuilder: (child, anim) =>
                                        ScaleTransition(scale: anim, child: child),
                                    child: Icon(
                                      targetKm > 0
                                          ? Icons.flag_rounded
                                          : Icons.flag_outlined,
                                      key: ValueKey('dist_goal_${targetKm > 0}'),
                                      color: targetKm > 0 ? onRunAccent : textColor,
                                      size: 19,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            // Icon-only Map toggle (38x38, borderless, micro scale+fade icon switch)
                            BouncingWidget(
                              key: _mapToggleKey,
                              pressedScale: 0.80,
                              releaseOvershoot: 1.14,
                              onTap: _toggleMap,
                              child: AnimatedScale(
                                scale: mapEnabled ? 1.06 : 1.0,
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeOutBack,
                                child: AppFrostedSurface(
                                  enabled: frostedEnabled && !mapEnabled,
                                  intensity: blurIntensity,
                                  baseColor: mapEnabled ? runAccent : topBtnBg,
                                  isDark: isDark,
                                  width: 38,
                                  height: 38,
                                  shape: BoxShape.circle,
                                  backdropKey: _hudBackdropKey,
                                  border: frostedEnabled && !mapEnabled
                                      ? Border.all(
                                          color: (isDark ? Colors.white : Colors.black).withValues(alpha: isDark ? 0.12 : 0.08),
                                          width: 0.7,
                                        )
                                      : null,
                                  boxShadow: mapEnabled
                                      ? [
                                          BoxShadow(
                                            color: runAccent.withValues(alpha: 0.28),
                                            blurRadius: 10,
                                          ),
                                        ]
                                      : [],
                                  child: AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 200),
                                    transitionBuilder: (child, anim) =>
                                        ScaleTransition(scale: anim, child: child),
                                    child: Icon(
                                      mapEnabled ? Icons.map_rounded : Icons.map_outlined,
                                      key: ValueKey('map_ico_$mapEnabled'),
                                      size: 19,
                                      color: mapEnabled ? onRunAccent : textColor,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            // Icon-only optional GPS toggle (38x38, borderless)
                            BouncingWidget(
                              pressedScale: 0.80,
                              releaseOvershoot: 1.14,
                              onTap: _toggleLocationService,
                              child: AnimatedScale(
                                scale: gpsEnabled ? 1.06 : 1.0,
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeOutBack,
                                child: AppFrostedSurface(
                                  enabled: frostedEnabled && !gpsEnabled,
                                  intensity: blurIntensity,
                                  baseColor: gpsEnabled ? runAccent : topBtnBg,
                                  isDark: isDark,
                                  width: 38,
                                  height: 38,
                                  shape: BoxShape.circle,
                                  backdropKey: _hudBackdropKey,
                                  border: frostedEnabled && !gpsEnabled
                                      ? Border.all(
                                          color: (isDark ? Colors.white : Colors.black).withValues(alpha: isDark ? 0.12 : 0.08),
                                          width: 0.7,
                                        )
                                      : null,
                                  boxShadow: gpsEnabled
                                      ? [
                                          BoxShadow(
                                            color: runAccent.withValues(alpha: 0.28),
                                            blurRadius: 10,
                                          ),
                                        ]
                                      : [],
                                  child: AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 200),
                                    transitionBuilder: (child, anim) =>
                                        ScaleTransition(scale: anim, child: child),
                                    child: Icon(
                                      gpsEnabled
                                          ? Icons.gps_fixed_rounded
                                          : Icons.gps_off_rounded,
                                      key: ValueKey('gps_ico_$gpsEnabled'),
                                      size: 19,
                                      color: gpsEnabled ? onRunAccent : textColor,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            ProfileAvatarButton(
                              appState: widget.appState,
                              textColor: textColor,
                              borderColor: isPremiumBlack
                                  ? (isDark ? Colors.white24 : Colors.black12)
                                  : scheme.outlineVariant,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      // Slim borderless floating session / map selection pill
                      ValueListenableBuilder<RunTrackingSnapshot?>(
                        valueListenable: _snapshotNotifier,
                        builder: (context, snapshot, _) {
                          final bool isRunning = snapshot?.isRunning == true;
                          final bool isPaused = snapshot?.isPaused == true;
                          final String unitLabel = inMiles ? 'mi' : 'km';
                          final double displayGoal = targetKm > 0
                              ? (inMiles ? targetKm / 1.609344 : targetKm)
                              : 0.0;
                          final String goalSuffix = displayGoal > 0
                              ? ' • ${_formatGoalAmount(displayGoal)} $unitLabel Goal'
                              : '';
                          final String mapColorBadge = mapColorId == 'auto'
                              ? ''
                              : ' • ${mapColorId == "custom" ? "Custom" : mapColorOption.name}';
                          final String statusLabel = isRunning
                              ? (isPaused
                                  ? 'Run Paused$goalSuffix'
                                  : '${gpsEnabled ? "Live GPS Tracking" : "Live Timer Run"}$goalSuffix')
                              : (mapEnabled
                                  ? '${providerOption.name}$mapColorBadge'
                                  : (gpsEnabled ? 'Offline Route • No Data' : 'Timer Mode • Zero Data'));

                          return Builder(
                            builder: (pillCtx) {
                              return BouncingWidget(
                                onTap: () => _showMapSettingsDialog(
                                  anchorContext: pillCtx,
                                ),
                                child: AppFrostedSurface(
                                  enabled: frostedEnabled,
                                  intensity: blurIntensity,
                                  baseColor: hudBg,
                                  isDark: isDark,
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  borderRadius: BorderRadius.circular(20),
                                  backdropKey: _hudBackdropKey,
                                  border: frostedEnabled
                                      ? Border.all(
                                          color: (isDark ? Colors.white : Colors.black).withValues(alpha: isDark ? 0.12 : 0.08),
                                          width: 0.7,
                                        )
                                      : null,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: isDark ? 0.30 : 0.08),
                                      blurRadius: 10,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      LivePulseDot(
                                        color: isRunning
                                            ? (isPaused ? Colors.orange : liveColor)
                                            : (gpsEnabled ? liveColor : subTextColor),
                                        size: 7,
                                        isAnimating: (isRunning && !isPaused) || gpsEnabled,
                                      ),
                                      const SizedBox(width: 7),
                                      Flexible(
                                        child: AnimatedSwitcher(
                                          duration: const Duration(milliseconds: 220),
                                          switchInCurve: Curves.easeOutCubic,
                                          switchOutCurve: Curves.easeInCubic,
                                          transitionBuilder: (child, anim) =>
                                              FadeTransition(opacity: anim, child: child),
                                          child: Text(
                                            statusLabel,
                                            key: ValueKey(statusLabel),
                                            style: TextStyle(
                                              color: textColor,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Icon(Icons.expand_more_rounded, size: 15, color: subTextColor),
                                    ],
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),

              // Recenter button when user pans away on live map (40x40, borderless)
              if (mapEnabled)
                Positioned(
                  right: 20,
                  bottom: bottomSafe + 244,
                  child: ValueListenableBuilder<bool>(
                    valueListenable: _followUserNotifier,
                    builder: (context, following, _) {
                      return ValueListenableBuilder<LatLng?>(
                        valueListenable: _locationNotifier,
                        builder: (context, pos, _) {
                          final bool showBtn = !following && pos != null;
                          return AnimatedScale(
                            scale: showBtn ? 1.0 : 0.0,
                            duration: const Duration(milliseconds: 220),
                            curve: showBtn ? Curves.easeOutBack : Curves.easeInCubic,
                            child: IgnorePointer(
                              ignoring: !showBtn,
                              child: BouncingWidget(
                                onTap: () {
                                  if (pos == null) return;
                                  HapticFeedback.selectionClick();
                                  _followUserNotifier.value = true;
                                  _safeMoveMap(
                                    pos,
                                    16.5,
                                    duration: const Duration(milliseconds: 560),
                                  );
                                },
                                child: AppFrostedSurface(
                                  enabled: frostedEnabled,
                                  intensity: blurIntensity,
                                  baseColor: topBtnBg,
                                  isDark: isDark,
                                  width: 40,
                                  height: 40,
                                  shape: BoxShape.circle,
                                  backdropKey: _hudBackdropKey,
                                  border: frostedEnabled
                                      ? Border.all(
                                          color: (isDark ? Colors.white : Colors.black).withValues(alpha: isDark ? 0.12 : 0.08),
                                          width: 0.7,
                                        )
                                      : null,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.25),
                                      blurRadius: 10,
                                    ),
                                  ],
                                  child: Icon(Icons.my_location_rounded, color: runAccent, size: 19),
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),

              // 3. BOTTOM FLOATING HUD (borderless cards & controls)
              Positioned(
                left: 16,
                right: 16,
                bottom: bottomSafe + 82,
                child: ValueListenableBuilder<RunTrackingSnapshot?>(
                  valueListenable: _snapshotNotifier,
                  builder: (context, snapshot, _) {
                    final bool isRunning = snapshot?.isRunning == true;
                    final bool isPaused = snapshot?.isPaused == true;
                    final int elapsedSec = snapshot?.elapsedSeconds ?? 0;
                    final double distanceMeters = snapshot?.distanceMeters ?? 0.0;
                    final bool locationActive =
                        isRunning ? (snapshot?.useLocation == true) : gpsEnabled;

                    final double unitDiv = inMiles ? 1609.344 : 1000.0;
                    final String unitLabel = inMiles ? 'mi' : 'km';
                    final double displayGoal = targetKm > 0
                        ? (inMiles ? targetKm / 1.609344 : targetKm)
                        : 0.0;
                    final String goalBadge = displayGoal > 0
                        ? 'Goal: ${_formatGoalAmount(displayGoal)} $unitLabel'
                        : (locationActive ? '--:-- /$unitLabel' : 'Timer Mode');

                    final String distText = (locationActive || distanceMeters >= 5.0)
                        ? '${(distanceMeters / unitDiv).toStringAsFixed(2)} $unitLabel'
                        : '-- $unitLabel';
                    final String timeText = _formatClock(elapsedSec);
                    final String paceText = (locationActive && distanceMeters >= 5.0)
                        ? _formatPace(elapsedSec, distanceMeters, inMiles)
                        : goalBadge;
                    final String calorieBadge = !locationActive
                        ? '-- kcal'
                        : (distanceMeters < 5.0
                            ? '0 kcal'
                            : '${snapshot?.calories ?? 0} kcal');

                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _buildMetricCard(
                                icon: Icons.timer_outlined,
                                label: 'Time',
                                value: timeText,
                                badge: calorieBadge,
                                hudBg: hudBg,
                                textColor: textColor,
                                subTextColor: subTextColor,
                                frostedEnabled: frostedEnabled,
                                blurIntensity: blurIntensity,
                                isDark: isDark,
                                backdropKey: _hudBackdropKey,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Builder(
                                builder: (distCardCtx) => BouncingWidget(
                                  onTap: () => _showDistanceAndUnitsDialog(
                                    anchorContext: distCardCtx,
                                  ),
                                  child: _buildMetricCard(
                                    icon: Icons.route_rounded,
                                    label: 'Distance',
                                    value: distText,
                                    badge: paceText,
                                    hudBg: hudBg,
                                    textColor: textColor,
                                    subTextColor: subTextColor,
                                    frostedEnabled: frostedEnabled,
                                    blurIntensity: blurIntensity,
                                    isDark: isDark,
                                    backdropKey: _hudBackdropKey,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        // Row 2: Location/status pill + RUN / PAUSE / STOP button(s)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: ValueListenableBuilder<double?>(
                                valueListenable: _accuracyNotifier,
                                builder: (context, acc, _) {
                                  return Builder(
                                    builder: (locCardCtx) {
                                      return BouncingWidget(
                                        onTap: () => _showMapSettingsDialog(
                                          anchorContext: locCardCtx,
                                        ),
                                        child: AppFrostedSurface(
                                          enabled: frostedEnabled,
                                          intensity: blurIntensity,
                                          baseColor: hudBg,
                                          isDark: isDark,
                                          constraints: const BoxConstraints(minHeight: 62),
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 15, vertical: 8),
                                          borderRadius: BorderRadius.circular(22),
                                          backdropKey: _hudBackdropKey,
                                          border: frostedEnabled
                                              ? Border.all(
                                                  color: (isDark ? Colors.white : Colors.black).withValues(alpha: isDark ? 0.11 : 0.08),
                                                  width: 0.7,
                                                )
                                              : null,
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black.withValues(
                                                  alpha: isDark ? 0.35 : 0.08),
                                              blurRadius: 14,
                                              offset: const Offset(0, 4),
                                            ),
                                          ],
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              Row(
                                                children: [
                                                  MicroValueSwitcher(
                                                    alignment: Alignment.center,
                                                    child: Icon(
                                                      gpsEnabled
                                                          ? Icons.location_on_outlined
                                                          : Icons.shield_outlined,
                                                      key: ValueKey('loc_ico_$gpsEnabled'),
                                                      size: 13,
                                                      color: subTextColor,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Expanded(
                                                    child: MicroValueSwitcher(
                                                      alignment: Alignment.centerLeft,
                                                      child: CraftShimmerSweep(
                                                        key: ValueKey('loc_sub_${gpsEnabled}_${acc?.round()}_$isRunning'),
                                                        active: isRunning && gpsEnabled && acc == null,
                                                        baseColor: subTextColor,
                                                        highlightColor: textColor,
                                                        child: Text(
                                                          gpsEnabled
                                                              ? (acc != null
                                                                  ? 'Local GPS • ±${acc.round()}m'
                                                                  : (isRunning ? 'Acquiring GPS...' : 'Local GPS • Ready'))
                                                              : 'Location Off • Private',
                                                          style: TextStyle(
                                                              color: subTextColor,
                                                              fontSize: 11,
                                                              height: 1.2),
                                                          maxLines: 1,
                                                          overflow: TextOverflow.ellipsis,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 3),
                                              MicroValueSwitcher(
                                                alignment: Alignment.centerLeft,
                                                child: Text(
                                                  mapEnabled
                                                      ? '${providerOption.name} • No Tracking'
                                                      : (gpsEnabled
                                                          ? 'Route Plots Offline'
                                                          : 'Stopwatch Run'),
                                                  key: ValueKey('loc_title_${mapEnabled}_${gpsEnabled}_${providerOption.id}'),
                                                  style: TextStyle(
                                                    color: textColor,
                                                    fontSize: 14,
                                                    height: 1.2,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  );
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 240),
                              switchInCurve: Curves.easeOutBack,
                              switchOutCurve: Curves.easeInCubic,
                              transitionBuilder: (child, anim) => ScaleTransition(
                                scale: anim,
                                child: FadeTransition(opacity: anim, child: child),
                              ),
                              child: !isRunning
                                  ? BouncingWidget(
                                      key: const ValueKey('run_btn'),
                                      pressedScale: 0.85,
                                      releaseOvershoot: 1.12,
                                      onTap: _startRun,
                                      child: Container(
                                        height: 62,
                                        padding: const EdgeInsets.symmetric(horizontal: 26),
                                        decoration: BoxDecoration(
                                          color: runAccent,
                                          borderRadius: BorderRadius.circular(22),
                                          boxShadow: [
                                            BoxShadow(
                                              color: runAccent.withValues(alpha: 0.25),
                                              blurRadius: 16,
                                              offset: const Offset(0, 6),
                                            ),
                                          ],
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              'RUN',
                                              style: TextStyle(
                                                color: onRunAccent,
                                                fontSize: 16,
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: 0.6,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            RunningShoeIcon(
                                              color: onRunAccent,
                                              size: 22,
                                            ),
                                          ],
                                        ),
                                      ),
                                    )
                                  : Row(
                                      key: const ValueKey('active_btns'),
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        BouncingWidget(
                                          pressedScale: 0.84,
                                          releaseOvershoot: 1.12,
                                          onTap: _togglePauseResume,
                                          child: AppFrostedSurface(
                                            enabled: frostedEnabled && !isPaused,
                                            intensity: blurIntensity,
                                            baseColor: isPaused ? runAccent : hudBg,
                                            isDark: isDark,
                                            height: 62,
                                            padding: const EdgeInsets.symmetric(horizontal: 18),
                                            borderRadius: BorderRadius.circular(22),
                                            backdropKey: _hudBackdropKey,
                                            border: frostedEnabled && !isPaused
                                                ? Border.all(
                                                    color: (isDark ? Colors.white : Colors.black).withValues(alpha: isDark ? 0.12 : 0.08),
                                                    width: 0.7,
                                                  )
                                                : null,
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black.withValues(
                                                    alpha: isDark ? 0.30 : 0.08),
                                                blurRadius: 12,
                                                offset: const Offset(0, 4),
                                              ),
                                            ],
                                            child: AnimatedSwitcher(
                                              duration: const Duration(milliseconds: 200),
                                              switchInCurve: Curves.easeOutBack,
                                              switchOutCurve: Curves.easeInCubic,
                                              transitionBuilder: (child, anim) =>
                                                  ScaleTransition(scale: anim, child: child),
                                              child: Icon(
                                                isPaused
                                                    ? Icons.play_arrow_rounded
                                                    : Icons.pause_rounded,
                                                key: ValueKey('run_pause_$isPaused'),
                                                color: isPaused ? onRunAccent : textColor,
                                                size: 26,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        BouncingWidget(
                                          pressedScale: 0.84,
                                          releaseOvershoot: 1.12,
                                          onTap: _finishRun,
                                          child: Container(
                                            height: 62,
                                            padding: const EdgeInsets.symmetric(horizontal: 18),
                                            decoration: BoxDecoration(
                                              color: Colors.redAccent,
                                              borderRadius: BorderRadius.circular(22),
                                            ),
                                            child: const Icon(
                                              Icons.stop_rounded,
                                              color: Colors.white,
                                              size: 26,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
          ),
        );
      },
    );
  }

  Widget _buildMetricCard({
    required IconData icon,
    required String label,
    required String value,
    required String badge,
    required Color hudBg,
    required Color textColor,
    required Color subTextColor,
    required bool frostedEnabled,
    required double blurIntensity,
    required bool isDark,
    BackdropKey? backdropKey,
  }) {
    return AppFrostedSurface(
      enabled: frostedEnabled,
      intensity: blurIntensity,
      baseColor: hudBg,
      isDark: isDark,
      backdropKey: backdropKey,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
      borderRadius: BorderRadius.circular(22),
      border: frostedEnabled
          ? Border.all(
              color: (isDark ? Colors.white : Colors.black).withValues(alpha: isDark ? 0.11 : 0.08),
              width: 0.7,
            )
          : null,
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.18),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 13, color: subTextColor),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(color: subTextColor, fontSize: 11, fontWeight: FontWeight.w500),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              MicroValueSwitcher(
                alignment: Alignment.centerRight,
                child: Text(
                  badge,
                  key: ValueKey('metric_badge_${label}_$badge'),
                  style: TextStyle(
                    color: subTextColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: CraftNumberPop(
              text: value,
              style: TextStyle(
                color: textColor,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveMap({
    required bool isDark,
    required Color runAccent,
    required Color liveColor,
    required String providerId,
    required String cartoApiKey,
    required String mapColorId,
    required int customMapColorValue,
    required bool inMiles,
  }) {
    final String tileUrl = MapTileConfig.buildTileUrl(
      providerId: providerId,
      isDark: isDark,
      cartoApiKey: cartoApiKey,
      mapColorId: mapColorId,
    );
    final List<String> subdomains = MapTileConfig.getSubdomains(providerId);
    final ColorFilter? colorFilter = MapTileConfig.resolveColorFilter(
      providerId: providerId,
      isDark: isDark,
      mapColorId: mapColorId,
      customColorValue: customMapColorValue,
    );
    final mapColorOpt = MapTileConfig.getColorOption(mapColorId);
    final Color mapBg = isDark
        ? (mapColorId == 'custom'
            ? HSLColor.fromColor(Color(customMapColorValue))
                .withSaturation(0.35)
                .withLightness(0.06)
                .toColor()
            : (mapColorOpt.darkBg ?? const Color(0xFF0A0C10)))
        : const Color(0xFFF2F2F7);

    final providerOpt = MapTileConfig.getOption(providerId);
    if (_lastClampedProviderId != providerId) {
      _lastClampedProviderId = providerId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        try {
          final camera = _mapController.camera;
          if (camera.zoom > providerOpt.maxZoom ||
              camera.zoom < providerOpt.minZoom) {
            _mapController.move(
              camera.center,
              camera.zoom.clamp(providerOpt.minZoom, providerOpt.maxZoom).toDouble(),
            );
          }
        } catch (_) {}
      });
    }

    // Key TileLayer on provider + light/dark URL mode + key hash so tint-only changes
    // never tear down HTTP connections and the raw API key never appears in widget keys.
    final bool useCartoDark =
        mapColorId == 'auto' ? isDark : mapColorId != 'natural';
    final String urlMode = providerId == 'carto' ? (useCartoDark ? 'dark' : 'light') : 'std';
    final String providerKey = '${providerId}_${urlMode}_${cartoApiKey.hashCode}';
    if (_tileProviderKey != providerKey || _activeTileProvider == null) {
      _tileProviderKey = providerKey;
      _activeTileProvider = NetworkTileProvider(
        headers: MapTileConfig.buildHeaders(),
      );
    }

    Widget tileLayer = TileLayer(
      key: ValueKey(providerKey),
      urlTemplate: tileUrl,
      subdomains: subdomains,
      tileProvider: _activeTileProvider!,
      userAgentPackageName: 'com.chathushka.workouts',
      minZoom: providerOpt.minZoom,
      maxZoom: providerOpt.maxZoom,
      maxNativeZoom: providerOpt.maxNativeZoom,
      keepBuffer: 1,
      panBuffer: 1,
      tileDisplay: const TileDisplay.instantaneous(),
      evictErrorTileStrategy: EvictErrorTileStrategy.dispose,
    );

    if (colorFilter != null) {
      tileLayer = ColorFiltered(
        colorFilter: colorFilter,
        child: tileLayer,
      );
    }

    final Widget mapWidget = Listener(
      onPointerDown: (_) => widget.onMapTouchActiveChanged?.call(true),
      onPointerUp: (_) => widget.onMapTouchActiveChanged?.call(false),
      onPointerCancel: (_) => widget.onMapTouchActiveChanged?.call(false),
      child: RepaintBoundary(
        child: FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            backgroundColor: mapBg,
            initialCenter: _locationNotifier.value ?? _defaultCenter,
            initialZoom: MapTileConfig.clampZoom(
              providerId,
              _locationNotifier.value != null ? 16.0 : 14.0,
            ),
            minZoom: providerOpt.minZoom,
            maxZoom: providerOpt.maxZoom,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
            ),
            onPositionChanged: (camera, hasGesture) {
              if (hasGesture) {
                _stopMapAnimation();
                if (_followUserNotifier.value) {
                  _followUserNotifier.value = false;
                }
              }
            },
          ),
          children: [
            RepaintBoundary(child: tileLayer),
            RepaintBoundary(
              child: ValueListenableBuilder<List<RunPoint>>(
                valueListenable: _routePointsNotifier,
                builder: (context, pts, _) {
                  if (_cachedRouteLatLngs.length < 2) return const SizedBox.shrink();
                  final latLngs = List<LatLng>.unmodifiable(_cachedRouteLatLngs);
                  return PolylineLayer(
                    polylines: [
                      Polyline(
                        points: latLngs,
                        strokeWidth: 9.0,
                        color: runAccent.withValues(alpha: 0.28),
                      ),
                      Polyline(
                        points: latLngs,
                        strokeWidth: 4.5,
                        color: runAccent,
                      ),
                    ],
                  );
                },
              ),
            ),
            RepaintBoundary(
              child: ValueListenableBuilder<LatLng?>(
                valueListenable: _locationNotifier,
                builder: (context, pos, _) {
                  if (pos == null) return const SizedBox.shrink();
                  return ValueListenableBuilder<RunTrackingSnapshot?>(
                    valueListenable: _snapshotNotifier,
                    builder: (context, snap, _) {
                      final double distM = snap?.distanceMeters ?? 0.0;
                      final double unitDiv = inMiles ? 1609.344 : 1000.0;
                      final String unitLabel = inMiles ? 'mi' : 'km';
                      final bool locationActive = snap?.isRunning == true
                          ? snap!.useLocation
                          : widget.appState.runLocationEnabled;
                      final bool showBubble =
                          locationActive && (snap?.isRunning == true || distM >= 5.0);
                      final String bubbleText = '${(distM / unitDiv).toStringAsFixed(1)} $unitLabel';

                      return MarkerLayer(
                        markers: [
                          Marker(
                            point: pos,
                            width: 110,
                            height: 82,
                            alignment: Alignment.center,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (showBubble)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(14),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: 0.28),
                                          blurRadius: 8,
                                          offset: const Offset(0, 3),
                                        ),
                                      ],
                                    ),
                                    child: Text(
                                      bubbleText,
                                      style: const TextStyle(
                                        color: Colors.black,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  )
                                else
                                  const SizedBox(height: 24),
                                const SizedBox(height: 6),
                                TweenAnimationBuilder<double>(
                                  tween: Tween<double>(begin: 0.0, end: 1.0),
                                  duration: const Duration(milliseconds: 360),
                                  curve: Curves.easeOutBack,
                                  builder: (context, scale, child) =>
                                      Transform.scale(scale: scale, child: child),
                                  child: LivePulseDot(
                                    color: liveColor,
                                    size: 13,
                                    isAnimating: true,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
            _buildMapAttributionPill(
              providerOpt: providerOpt,
              isDark: isDark,
              bottomSafe: MediaQuery.of(context).padding.bottom,
            ),
          ],
        ),
      ),
    );

    return ValueListenableBuilder<bool>(
      valueListenable: widget.isActiveListenable ?? _fallbackActiveNotifier,
      builder: (context, isActive, child) {
        return TickerMode(
          enabled: isActive,
          child: child!,
        );
      },
      child: mapWidget,
    );
  }

  Widget _buildOfflineCanvas({
    required bool isDark,
    required Color runAccent,
    required Color liveColor,
    required Color textColor,
    required Color subTextColor,
    required Color hudBg,
    required bool gpsEnabled,
  }) {
    return ValueListenableBuilder<List<RunPoint>>(
      valueListenable: _routePointsNotifier,
      builder: (context, pts, _) {
        return Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: RoutePreviewCanvas(
                points: pts,
                routeColor: runAccent,
                gridColor: isDark
                    ? Colors.white.withValues(alpha: 0.045)
                    : Colors.black.withValues(alpha: 0.045),
                padding: const EdgeInsets.fromLTRB(36, 165, 36, 250),
              ),
            ),
            if (pts.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 70),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          LivePulseDot(
                            color: gpsEnabled ? liveColor : runAccent,
                            size: 32,
                            isAnimating: gpsEnabled,
                          ),
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: hudBg,
                              shape: BoxShape.circle,
                            ),
                            child: gpsEnabled
                                ? Icon(
                                    Icons.satellite_alt_rounded,
                                    color: liveColor,
                                    size: 28,
                                  )
                                : Center(
                                    child: RunningShoeIcon(
                                      color: runAccent,
                                      size: 28,
                                    ),
                                  ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        gpsEnabled ? 'GPS Ready • Offline Canvas' : 'Timer Mode • Zero Data',
                        style: TextStyle(
                          color: textColor,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Tap Map above for free OpenStreetMap or Carto',
                        style: TextStyle(color: subTextColor, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

Widget _runColorPillChoice({
  required String label,
  required Color swatch,
  required bool selected,
  required Color accent,
  required Color onAccent,
  required Color cardBg,
  required Color textColor,
  required VoidCallback onTap,
  bool isCustom = false,
}) {
  return BouncingWidget(
    onTap: () {
      HapticFeedback.selectionClick();
      onTap();
    },
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: selected ? accent : cardBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: swatch,
              shape: BoxShape.circle,
            ),
            child: isCustom
                ? Icon(
                    Icons.colorize_rounded,
                    size: 8,
                    color: swatch.computeLuminance() > 0.5 ? Colors.black : Colors.white,
                  )
                : null,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: selected ? onAccent : textColor,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    ),
  );
}

Widget _runPillChoice({
  required String label,
  required bool selected,
  required Color accent,
  required Color onAccent,
  required Color cardBg,
  required Color textColor,
  required VoidCallback onTap,
}) {
  return BouncingWidget(
    onTap: () {
      HapticFeedback.selectionClick();
      onTap();
    },
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
      decoration: BoxDecoration(
        color: selected ? accent : cardBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: selected ? onAccent : textColor,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
  );
}

class _MapSettingsDialog extends StatefulWidget {
  final WorkoutState appState;
  final bool isDark;
  final Color dialogBg;
  final Color cardBg;
  final Color textColor;
  final Color subTextColor;
  final Color accent;
  final Color onAccent;
  final Future<bool?> Function() onRequestConsentDialog;

  const _MapSettingsDialog({
    required this.appState,
    required this.isDark,
    required this.dialogBg,
    required this.cardBg,
    required this.textColor,
    required this.subTextColor,
    required this.accent,
    required this.onAccent,
    required this.onRequestConsentDialog,
  });

  @override
  State<_MapSettingsDialog> createState() => _MapSettingsDialogState();
}

class _MapSettingsDialogState extends State<_MapSettingsDialog> {
  late final TextEditingController _apiController;
  late String _selectedProvider;
  late String _selectedColorId;
  late Color _selectedCustomColor;

  @override
  void initState() {
    super.initState();
    _apiController = TextEditingController(text: widget.appState.runCartoApiKey);
    _selectedProvider = widget.appState.runMapProvider;
    _selectedColorId = widget.appState.runMapColorId;
    _selectedCustomColor = Color(widget.appState.runMapCustomColorValue);
  }

  @override
  void dispose() {
    _apiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: widget.dialogBg,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      title: PopupStaggerItem(
        index: 0,
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: widget.accent.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.map_rounded, color: widget.accent, size: 19),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Map & Style',
                style: TextStyle(color: widget.textColor, fontSize: 19, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PopupStaggerItem(
              index: 1,
              child: Text(
                'MAP PROVIDER',
                style: TextStyle(
                  color: widget.subTextColor,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                ),
              ),
            ),
            const SizedBox(height: 8),
            ...MapTileConfig.providers.asMap().entries.map((entry) {
              final int idx = entry.key;
              final provider = entry.value;
              final bool isSel = _selectedProvider == provider.id;
              return PopupStaggerItem(
                index: 2 + idx,
                child: BouncingWidget(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _selectedProvider = provider.id);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    decoration: BoxDecoration(
                      color: isSel
                          ? widget.accent.withValues(alpha: widget.isDark ? 0.18 : 0.12)
                          : widget.cardBg,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          provider.requiresApiKey
                              ? Icons.vpn_key_outlined
                              : Icons.public_rounded,
                          color: isSel ? widget.accent : widget.subTextColor,
                          size: 18,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                provider.name,
                                style: TextStyle(
                                  color: widget.textColor,
                                  fontSize: 14,
                                  fontWeight: isSel ? FontWeight.bold : FontWeight.w600,
                                ),
                              ),
                              Text(
                                provider.subtitle,
                                style: TextStyle(color: widget.subTextColor, fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 200),
                          switchInCurve: Curves.easeOutBack,
                          switchOutCurve: Curves.easeInCubic,
                          transitionBuilder: (child, anim) => ScaleTransition(
                            scale: anim,
                            child: FadeTransition(opacity: anim, child: child),
                          ),
                          child: isSel
                              ? Icon(
                                  Icons.check_circle_rounded,
                                  key: ValueKey('chk_${provider.id}'),
                                  color: widget.accent,
                                  size: 18,
                                )
                              : const SizedBox(width: 18, height: 18),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
            AnimatedSize(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              child: _selectedProvider == 'carto'
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 6),
                        TextField(
                          controller: _apiController,
                          obscureText: true,
                          autocorrect: false,
                          enableSuggestions: false,
                          style: TextStyle(color: widget.textColor, fontSize: 13),
                          cursorColor: widget.accent,
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: widget.cardBg,
                            hintText: 'Paste your Carto.com API key here',
                            hintStyle: TextStyle(color: widget.subTextColor, fontSize: 13),
                            prefixIcon: Icon(Icons.key_rounded, color: widget.subTextColor, size: 18),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide.none,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 12),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Your key is stored locally on your device only.',
                          style: TextStyle(color: widget.subTextColor, fontSize: 11),
                        ),
                      ],
                    )
                  : const SizedBox.shrink(),
            ),
            const SizedBox(height: 16),
            PopupStaggerItem(
              index: 6,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'MAP COLOR',
                    style: TextStyle(
                      color: widget.subTextColor,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ...MapTileConfig.colorOptions.map((opt) {
                        final bool isSel = _selectedColorId == opt.id;
                        return _runColorPillChoice(
                          label: opt.name,
                          swatch: opt.previewColor,
                          selected: isSel,
                          accent: widget.accent,
                          onAccent: widget.onAccent,
                          cardBg: widget.cardBg,
                          textColor: widget.textColor,
                          onTap: () => setState(() => _selectedColorId = opt.id),
                        );
                      }),
                      _runColorPillChoice(
                        label: 'Custom',
                        swatch: _selectedCustomColor,
                        isCustom: true,
                        selected: _selectedColorId == 'custom',
                        accent: widget.accent,
                        onAccent: widget.onAccent,
                        cardBg: widget.cardBg,
                        textColor: widget.textColor,
                        onTap: () => setState(() => _selectedColorId = 'custom'),
                      ),
                    ],
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    child: _selectedColorId == 'custom'
                        ? Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: widget.cardBg,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: SizedBox(
                                  width: 245,
                                  child: ColorPicker(
                                    pickerColor: _selectedCustomColor,
                                    onColorChanged: (col) =>
                                        setState(() => _selectedCustomColor = col),
                                    colorPickerWidth: 235,
                                    pickerAreaHeightPercent: 0.56,
                                    enableAlpha: false,
                                    displayThumbColor: false,
                                    hexInputBar: false,
                                    labelTypes: const [],
                                    portraitOnly: true,
                                    pickerAreaBorderRadius:
                                        const BorderRadius.all(Radius.circular(14)),
                                  ),
                                ),
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        BouncingWidget(
          onTap: () => Navigator.pop(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Text('Cancel', style: TextStyle(color: widget.subTextColor)),
          ),
        ),
        BouncingWidget(
          onTap: () async {
            widget.appState.setRunMapProvider(_selectedProvider);
            if (_selectedProvider == 'carto') {
              widget.appState.setRunCartoApiKey(_apiController.text);
            }
            widget.appState.setRunMapColor(
              _selectedColorId,
              customColorValue: _selectedCustomColor.toARGB32(),
            );
            Navigator.pop(context);

            if (!widget.appState.runMapEnabled) {
              if (!widget.appState.runMapConsentAccepted) {
                final bool? ok = await widget.onRequestConsentDialog();
                if (ok == true) {
                  widget.appState.setRunMapConsent(true, enableMap: true);
                }
              } else {
                widget.appState.setRunMapEnabled(true);
              }
            }
          },
          child: Container(
            decoration: BoxDecoration(
              color: widget.accent,
              borderRadius: BorderRadius.circular(20),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            child: Text(
              _selectedProvider == 'carto' ? 'Connect Map' : 'Save',
              style: TextStyle(color: widget.onAccent, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ],
    );
  }
}

class _DistanceGoalDialog extends StatefulWidget {
  final WorkoutState appState;
  final Color dialogBg;
  final Color cardBg;
  final Color textColor;
  final Color subTextColor;
  final Color accent;
  final Color onAccent;
  final String Function(double) formatGoalAmount;
  final Future<void> Function() onConfigUpdated;

  const _DistanceGoalDialog({
    required this.appState,
    required this.dialogBg,
    required this.cardBg,
    required this.textColor,
    required this.subTextColor,
    required this.accent,
    required this.onAccent,
    required this.formatGoalAmount,
    required this.onConfigUpdated,
  });

  @override
  State<_DistanceGoalDialog> createState() => _DistanceGoalDialogState();
}

class _DistanceGoalDialogState extends State<_DistanceGoalDialog> {
  late bool _selectedMiles;
  late double _displayGoal;
  late final TextEditingController _customDistController;
  static final RegExp _decimalRe = RegExp(r'^\d*\.?\d*');

  @override
  void initState() {
    super.initState();
    _selectedMiles = widget.appState.runUseMiles;
    final double selectedKm = widget.appState.runTargetDistanceKm;
    _displayGoal = selectedKm > 0
        ? (_selectedMiles ? selectedKm / 1.609344 : selectedKm)
        : 0.0;
    _customDistController = TextEditingController(
      text: _displayGoal > 0 ? widget.formatGoalAmount(_displayGoal) : '',
    );
  }

  @override
  void dispose() {
    _customDistController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final String unitLabel = _selectedMiles ? 'mi' : 'km';
    final List<double> presets = _selectedMiles
        ? const [0.0, 1.0, 3.0, 5.0, 10.0, 13.1, 26.2]
        : const [0.0, 1.0, 3.0, 5.0, 10.0, 21.1, 42.2];

    return AlertDialog(
      backgroundColor: widget.dialogBg,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      title: PopupStaggerItem(
        index: 0,
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: widget.accent.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.flag_rounded, color: widget.accent, size: 19),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Distance & Units',
                style: TextStyle(color: widget.textColor, fontSize: 19, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PopupStaggerItem(
              index: 1,
              child: Text(
                'DISTANCE UNIT',
                style: TextStyle(
                  color: widget.subTextColor,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                ),
              ),
            ),
            const SizedBox(height: 8),
            PopupStaggerItem(
              index: 2,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _runPillChoice(
                    label: 'Kilometers (km)',
                    selected: !_selectedMiles,
                    accent: widget.accent,
                    onAccent: widget.onAccent,
                    cardBg: widget.cardBg,
                    textColor: widget.textColor,
                    onTap: () {
                      if (!_selectedMiles) return;
                      setState(() {
                        final double parsed =
                            double.tryParse(_customDistController.text.trim()) ??
                                _displayGoal;
                        _displayGoal = parsed > 0 ? parsed * 1.609344 : 0.0;
                        _selectedMiles = false;
                        _customDistController.text =
                            _displayGoal > 0 ? widget.formatGoalAmount(_displayGoal) : '';
                      });
                    },
                  ),
                  _runPillChoice(
                    label: 'Miles (mi)',
                    selected: _selectedMiles,
                    accent: widget.accent,
                    onAccent: widget.onAccent,
                    cardBg: widget.cardBg,
                    textColor: widget.textColor,
                    onTap: () {
                      if (_selectedMiles) return;
                      setState(() {
                        final double parsed =
                            double.tryParse(_customDistController.text.trim()) ??
                                _displayGoal;
                        _displayGoal = parsed > 0 ? parsed / 1.609344 : 0.0;
                        _selectedMiles = true;
                        _customDistController.text =
                            _displayGoal > 0 ? widget.formatGoalAmount(_displayGoal) : '';
                      });
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            PopupStaggerItem(
              index: 3,
              child: Text(
                'DISTANCE GOAL',
                style: TextStyle(
                  color: widget.subTextColor,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                ),
              ),
            ),
            const SizedBox(height: 8),
            PopupStaggerItem(
              index: 4,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: presets.map((g) {
                  final String label;
                  if (g == 0.0) {
                    label = 'Open';
                  } else if (g == 21.1 || g == 13.1) {
                    label = 'Half (${widget.formatGoalAmount(g)})';
                  } else if (g == 42.2 || g == 26.2) {
                    label = 'Full (${widget.formatGoalAmount(g)})';
                  } else {
                    label = '${widget.formatGoalAmount(g)} $unitLabel';
                  }
                  final bool isSelected = (_displayGoal - g).abs() < 0.02;
                  return _runPillChoice(
                    label: label,
                    selected: isSelected,
                    accent: widget.accent,
                    onAccent: widget.onAccent,
                    cardBg: widget.cardBg,
                    textColor: widget.textColor,
                    onTap: () {
                      setState(() {
                        _displayGoal = g;
                        _customDistController.text =
                            g > 0 ? widget.formatGoalAmount(g) : '';
                      });
                    },
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 12),
            PopupStaggerItem(
              index: 5,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'CUSTOM DISTANCE',
                    style: TextStyle(
                      color: widget.subTextColor,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _customDistController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    maxLength: 6,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(_decimalRe),
                    ],
                    style: TextStyle(
                      color: widget.textColor,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                    cursorColor: widget.accent,
                    onChanged: (val) {
                      final double? parsed = double.tryParse(val.trim());
                      setState(() {
                        _displayGoal =
                            (parsed != null && parsed.isFinite && parsed > 0)
                                ? parsed.clamp(0.0, 200.0).toDouble()
                                : 0.0;
                      });
                    },
                    decoration: InputDecoration(
                      counterText: '',
                      filled: true,
                      fillColor: widget.cardBg,
                      hintText: 'Enter custom goal (0 = Open run)',
                      hintStyle: TextStyle(color: widget.subTextColor, fontSize: 13),
                      prefixIcon: Icon(Icons.straighten_rounded, color: widget.subTextColor, size: 18),
                      suffixText: unitLabel,
                      suffixStyle: TextStyle(
                        color: widget.textColor,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            PopupStaggerItem(
              index: 6,
              child: BouncingWidget(
                onTap: () async {
                  await showBodyProfileDialog(
                    context: context,
                    appState: widget.appState,
                  );
                  if (mounted) setState(() {});
                  await widget.onConfigUpdated();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: widget.cardBg,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.monitor_weight_outlined, color: widget.accent, size: 19),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Calorie Body Profile',
                              style: TextStyle(
                                color: widget.textColor,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              widget.appState.hasCalorieProfile
                                  ? '${widget.appState.effectiveWeightKg.round()} kg • ${widget.appState.effectiveHeightCm.round()} cm • Age ${widget.appState.effectiveAge}'
                                  : 'Add weight & height for accurate kcal',
                              style: TextStyle(color: widget.subTextColor, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: widget.subTextColor, size: 18),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        BouncingWidget(
          onTap: () => Navigator.pop(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Text('Cancel', style: TextStyle(color: widget.subTextColor)),
          ),
        ),
        BouncingWidget(
          onTap: () async {
            final String raw = _customDistController.text.trim();
            final double customParsed = double.tryParse(raw) ?? _displayGoal;
            final double cleanDisplay = customParsed > 0 ? customParsed : 0.0;
            final double goalKm = cleanDisplay > 0
                ? (_selectedMiles ? cleanDisplay * 1.609344 : cleanDisplay)
                : 0.0;

            widget.appState.setRunUseMiles(_selectedMiles);
            widget.appState.setRunTargetDistanceKm(goalKm);
            Navigator.pop(context);
            await widget.onConfigUpdated();
          },
          child: Container(
            decoration: BoxDecoration(
              color: widget.accent,
              borderRadius: BorderRadius.circular(20),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            child: Text(
              'Apply Goal',
              style: TextStyle(color: widget.onAccent, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ],
    );
  }
}
