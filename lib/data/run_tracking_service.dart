import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';
import '../models/workout_models.dart';

class RunTrackingSnapshot {
  final String status; // 'idle' | 'running' | 'paused' | 'stopped'
  final bool isRunning;
  final bool isPaused;
  final bool useLocation;
  final int startEpochMs;
  final int elapsedSeconds;
  final double distanceMeters;
  final double currentSpeedMps;
  final int calories;
  final double? accuracyMeters;
  final double? currentLat;
  final double? currentLng;
  final bool isIncremental;
  final List<RunPoint> routePoints;

  const RunTrackingSnapshot({
    required this.status,
    required this.isRunning,
    required this.isPaused,
    required this.useLocation,
    required this.startEpochMs,
    required this.elapsedSeconds,
    required this.distanceMeters,
    required this.currentSpeedMps,
    required this.calories,
    required this.accuracyMeters,
    required this.currentLat,
    required this.currentLng,
    this.isIncremental = false,
    required this.routePoints,
  });

  factory RunTrackingSnapshot.fromMap(Map<dynamic, dynamic> map) {
    final rawPoints = (map['routePoints'] as List?) ?? const [];
    final points = <RunPoint>[];
    for (final entry in rawPoints) {
      if (entry is! Map) continue;
      final lat = entry['lat'];
      final lng = entry['lng'];
      if (lat is! num || lng is! num || !lat.isFinite || !lng.isFinite) continue;
      if (lat < -90 || lat > 90 || lng < -180 || lng > 180) continue;
      final alt = entry['altitude'];
      final spd = entry['speed'];
      points.add(RunPoint(
        lat: lat.toDouble(),
        lng: lng.toDouble(),
        timestamp: DateTime.fromMillisecondsSinceEpoch(
          (entry['timestamp'] as num?)?.toInt() ??
              DateTime.now().millisecondsSinceEpoch,
        ),
        altitude: (alt is num && alt.isFinite) ? alt.toDouble() : null,
        speedMps: (spd is num && spd.isFinite) ? spd.toDouble() : null,
      ));
    }

    return RunTrackingSnapshot(
      status: map['status']?.toString() ?? 'idle',
      isRunning: map['isRunning'] as bool? ?? false,
      isPaused: map['isPaused'] as bool? ?? false,
      useLocation: map['useLocation'] as bool? ?? false,
      startEpochMs: (map['startEpochMs'] as num?)?.toInt() ?? 0,
      elapsedSeconds: (map['elapsedSeconds'] as num?)?.toInt() ?? 0,
      distanceMeters: (map['distanceMeters'] as num?)?.toDouble() ?? 0.0,
      currentSpeedMps: (map['currentSpeedMps'] as num?)?.toDouble() ?? 0.0,
      calories: (map['calories'] as num?)?.toInt() ?? 0,
      accuracyMeters: (map['accuracyMeters'] as num?)?.toDouble(),
      currentLat: (map['currentLat'] as num?)?.toDouble(),
      currentLng: (map['currentLng'] as num?)?.toDouble(),
      isIncremental: map['incremental'] as bool? ?? false,
      routePoints: points,
    );
  }
}

class RunTrackingService {
  static const MethodChannel _method =
      MethodChannel('com.chathushka.workouts/run_tracker');
  static const EventChannel _events =
      EventChannel('com.chathushka.workouts/run_tracker_events');

  static Stream<RunTrackingSnapshot>? _cachedStream;

  static Stream<RunTrackingSnapshot> get events {
    if (!Platform.isAndroid) {
      return const Stream.empty();
    }
    _cachedStream ??= _events
        .receiveBroadcastStream()
        .where((event) => event is Map)
        .map((event) => RunTrackingSnapshot.fromMap(
            Map<dynamic, dynamic>.from(event as Map)));
    return _cachedStream!;
  }

  static Future<bool> hasLocationPermission() async {
    if (!Platform.isAndroid) return false;
    try {
      return (await _method.invokeMethod<bool>('hasLocationPermission')) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> isLocationServiceEnabled() async {
    if (!Platform.isAndroid) return false;
    try {
      return (await _method.invokeMethod<bool>('isLocationServiceEnabled')) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> requestLocationPermission() async {
    if (!Platform.isAndroid) return false;
    try {
      return (await _method.invokeMethod<bool>('requestLocationPermission')) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> requestNotificationPermission() async {
    if (!Platform.isAndroid) return false;
    try {
      return (await _method.invokeMethod<bool>('requestNotificationPermission')) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<({double lat, double lng, double? accuracy})?> getCurrentFix() async {
    if (!Platform.isAndroid) return null;
    try {
      final res = await _method.invokeMethod<Map<dynamic, dynamic>>('getCurrentFix');
      if (res == null) return null;
      final lat = (res['lat'] as num?)?.toDouble();
      final lng = (res['lng'] as num?)?.toDouble();
      if (lat == null ||
          lng == null ||
          !lat.isFinite ||
          !lng.isFinite ||
          lat < -90 ||
          lat > 90 ||
          lng < -180 ||
          lng > 180) {
        return null;
      }
      final acc = (res['accuracy'] as num?)?.toDouble();
      return (
        lat: lat,
        lng: lng,
        accuracy: (acc != null && acc.isFinite) ? acc : null,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> startRun({
    required bool useLocation,
    required bool useMiles,
    double targetDistanceMeters = 0.0,
    double weightKg = 70.0,
    double heightCm = 170.0,
    int age = 28,
    String sex = 'unspecified',
    int progressColorArgb = 0xFFFFFFFF,
  }) async {
    if (!Platform.isAndroid) return;
    try {
      await _method.invokeMethod('startRun', {
        'useLocation': useLocation,
        'useMiles': useMiles,
        'targetDistanceMeters': targetDistanceMeters.isFinite
            ? targetDistanceMeters.clamp(0.0, 500000.0)
            : 0.0,
        'weightKg': weightKg.isFinite ? weightKg.clamp(25.0, 250.0) : 70.0,
        'heightCm': heightCm.isFinite ? heightCm.clamp(100.0, 250.0) : 170.0,
        'age': age.clamp(10, 100),
        'sex': sex,
        'progressColorArgb': progressColorArgb,
      });
    } catch (_) {}
  }

  static Future<void> updateRunConfig({
    required bool useMiles,
    required double targetDistanceMeters,
    required double weightKg,
    required double heightCm,
    required int age,
    required String sex,
    required int progressColorArgb,
  }) async {
    if (!Platform.isAndroid) return;
    try {
      await _method.invokeMethod('updateRunConfig', {
        'useMiles': useMiles,
        'targetDistanceMeters': targetDistanceMeters.isFinite
            ? targetDistanceMeters.clamp(0.0, 500000.0)
            : 0.0,
        'weightKg': weightKg.isFinite ? weightKg.clamp(25.0, 250.0) : 70.0,
        'heightCm': heightCm.isFinite ? heightCm.clamp(100.0, 250.0) : 170.0,
        'age': age.clamp(10, 100),
        'sex': sex,
        'progressColorArgb': progressColorArgb,
      });
    } catch (_) {}
  }

  static Future<void> pauseRun() async {
    if (!Platform.isAndroid) return;
    try {
      await _method.invokeMethod('pauseRun');
    } catch (_) {}
  }

  static Future<void> resumeRun() async {
    if (!Platform.isAndroid) return;
    try {
      await _method.invokeMethod('resumeRun');
    } catch (_) {}
  }

  static Future<void> stopRun() async {
    if (!Platform.isAndroid) return;
    try {
      await _method.invokeMethod('stopRun');
    } catch (_) {}
  }

  static Future<void> setRunLocationEnabled(bool enabled) async {
    if (!Platform.isAndroid) return;
    try {
      await _method.invokeMethod('setRunLocationEnabled', {'enabled': enabled});
    } catch (_) {}
  }

  static Future<RunTrackingSnapshot?> getActiveRunState() async {
    if (!Platform.isAndroid) return null;
    try {
      final res = await _method.invokeMethod<Map<dynamic, dynamic>>('getActiveRunState');
      if (res == null) return null;
      return RunTrackingSnapshot.fromMap(res);
    } catch (_) {
      return null;
    }
  }

  static Future<void> clearLastSnapshot() async {
    if (!Platform.isAndroid) return;
    try {
      await _method.invokeMethod('clearLastSnapshot');
    } catch (_) {}
  }
}
