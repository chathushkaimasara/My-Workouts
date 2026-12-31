import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';
import 'run_tracking_service.dart';

class RestTimerSnapshot {
  final bool isResting;
  final int remainingSeconds;
  final int totalSeconds;
  final String exerciseName;
  final String dayId;
  final String dayName;
  final bool completed;

  const RestTimerSnapshot({
    required this.isResting,
    required this.remainingSeconds,
    required this.totalSeconds,
    required this.exerciseName,
    required this.dayId,
    required this.dayName,
    this.completed = false,
  });

  factory RestTimerSnapshot.fromMap(Map<dynamic, dynamic> map) {
    return RestTimerSnapshot(
      isResting: map['isResting'] as bool? ?? false,
      remainingSeconds: (map['remainingSeconds'] as num?)?.toInt() ?? 0,
      totalSeconds: (map['totalSeconds'] as num?)?.toInt() ?? 60,
      exerciseName: map['exerciseName']?.toString() ?? '',
      dayId: map['dayId']?.toString() ?? '',
      dayName: map['dayName']?.toString() ?? '',
      completed: map['completed'] as bool? ?? false,
    );
  }
}

/// Bridges the in-app Active Rest timer with the native Android foreground
/// notification service ([RestTimerService]) so rest countdowns stay visible
/// and interactive (+15s / Skip) in Live Updates & notification shade.
class RestTimerService {
  static const MethodChannel _method =
      MethodChannel('com.chathushka.workouts/rest_timer');
  static const EventChannel _events =
      EventChannel('com.chathushka.workouts/rest_timer_events');

  static Stream<RestTimerSnapshot>? _cachedStream;
  static bool _hasRequestedPermissionThisSession = false;

  static Stream<RestTimerSnapshot> get events {
    if (!Platform.isAndroid) {
      return const Stream.empty();
    }
    _cachedStream ??= _events
        .receiveBroadcastStream()
        .where((event) => event is Map)
        .map((event) =>
            RestTimerSnapshot.fromMap(Map<dynamic, dynamic>.from(event as Map)));
    return _cachedStream!;
  }

  /// Ensures notification permission is granted on Android 13+ at most once per
  /// session so completing a set isn't blocked repeatedly if permission was denied.
  static Future<bool> ensureNotificationPermission() async {
    if (!Platform.isAndroid) return false;
    try {
      final alreadyGranted =
          (await _method.invokeMethod<bool>('hasNotificationPermission')) ?? false;
      if (alreadyGranted) return true;
      if (_hasRequestedPermissionThisSession) return false;
      _hasRequestedPermissionThisSession = true;
      return await RunTrackingService.requestNotificationPermission();
    } catch (_) {
      return false;
    }
  }

  static Future<bool> startRest({
    required int durationSeconds,
    String exerciseName = '',
    String dayId = '',
    String dayName = '',
    int progressColorArgb = 0xFFFFFFFF,
  }) async {
    if (!Platform.isAndroid) return false;
    try {
      // Request notification permission without delaying countdown start;
      // RestTimerService ticks every second and displays once granted.
      unawaited(ensureNotificationPermission());
      await _method.invokeMethod('startRest', {
        'durationSeconds': durationSeconds,
        'exerciseName': exerciseName,
        'dayId': dayId,
        'dayName': dayName,
        'progressColorArgb': progressColorArgb,
      });
      return true;
    } catch (_) {
      // Fall back cleanly to in-app pill if platform call fails.
      return false;
    }
  }

  static Future<void> addSeconds(int seconds) async {
    if (!Platform.isAndroid) return;
    try {
      await _method.invokeMethod('addRestSeconds', {'seconds': seconds});
    } catch (_) {}
  }

  static Future<void> stopRest() async {
    if (!Platform.isAndroid) return;
    try {
      await _method.invokeMethod('stopRest');
    } catch (_) {}
  }

  static Future<RestTimerSnapshot?> getActiveState() async {
    if (!Platform.isAndroid) return null;
    try {
      final res = await _method.invokeMethod<Map<dynamic, dynamic>>('getActiveRestState');
      if (res == null) return null;
      return RestTimerSnapshot.fromMap(res);
    } catch (_) {
      return null;
    }
  }
}
