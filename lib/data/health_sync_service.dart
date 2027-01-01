import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:health/health.dart';
import '../models/workout_models.dart';
import '../models/nutrition_models.dart';

enum HealthIntegrationAvailability {
  available,
  needsHealthConnectInstall,
  unavailable,
}

enum HealthSyncMetricKind {
  heartRate,
  activeCalories,
  totalCalories,
  steps,
  distanceMeters,
  workout,
  weightKg,
  heightMeters,
}

/// Platform-independent sample DTO so aggregation & smartwatch attribution
/// can run fast in pure Dart and be thoroughly unit-tested without device IPC.
class HealthSyncSample {
  final HealthSyncMetricKind kind;
  final double numericValue;
  final DateTime startTime;
  final DateTime endTime;
  final String sourceName;
  final String? sourceId;
  final String? uuid;
  final String? workoutActivityType;
  final double? workoutCalories;
  final double? workoutDistanceMeters;
  final int? workoutSteps;

  const HealthSyncSample({
    required this.kind,
    required this.numericValue,
    required this.startTime,
    required this.endTime,
    required this.sourceName,
    this.sourceId,
    this.uuid,
    this.workoutActivityType,
    this.workoutCalories,
    this.workoutDistanceMeters,
    this.workoutSteps,
  });
}

class TodayHealthOverview {
  final int todaySteps;
  final int todayActiveCalories;
  final int? latestHeartRate;
  final String? latestHeartRateSource;
  final int todayActiveMinutes;
  final double? latestWeightKg;
  final double? latestHeightCm;
  final List<String> connectedSources;
  final DateTime fetchedAt;

  const TodayHealthOverview({
    required this.todaySteps,
    required this.todayActiveCalories,
    this.latestHeartRate,
    this.latestHeartRateSource,
    required this.todayActiveMinutes,
    this.latestWeightKg,
    this.latestHeightCm,
    required this.connectedSources,
    required this.fetchedAt,
  });
}

class WatchWorkoutCandidate {
  final String id;
  final String activityTitle;
  final DateTime startTime;
  final DateTime endTime;
  final HealthSessionMetrics metrics;

  const WatchWorkoutCandidate({
    required this.id,
    required this.activityTitle,
    required this.startTime,
    required this.endTime,
    required this.metrics,
  });
}

class HealthSyncBatchResult {
  final bool authorized;
  final int updatedWorkoutSessions;
  final int updatedRunSessions;
  final List<WatchWorkoutCandidate> unmatchedWorkouts;
  final List<RunSession> importedWatchRuns;
  final int exportedRunsCount;
  final TodayHealthOverview? overview;
  final String message;

  const HealthSyncBatchResult({
    required this.authorized,
    this.updatedWorkoutSessions = 0,
    this.updatedRunSessions = 0,
    this.unmatchedWorkouts = const [],
    this.importedWatchRuns = const [],
    this.exportedRunsCount = 0,
    this.overview,
    this.message = '',
  });
}

class HealthSyncService {
  HealthSyncService._internal();
  static final HealthSyncService instance = HealthSyncService._internal();
  static const MethodChannel _platformChannel =
      MethodChannel('com.chathushka.workouts/run_tracker');

  static const List<HealthDataType> readTypes = [
    HealthDataType.HEART_RATE,
    HealthDataType.ACTIVE_ENERGY_BURNED,
    HealthDataType.TOTAL_CALORIES_BURNED,
    HealthDataType.WORKOUT,
    HealthDataType.STEPS,
    HealthDataType.DISTANCE_DELTA,
    HealthDataType.WEIGHT,
    HealthDataType.HEIGHT,
  ];

  static final List<HealthDataAccess> readPermissions = List<HealthDataAccess>.filled(
    readTypes.length,
    HealthDataAccess.READ,
  );

  static const List<HealthDataType> runningWriteTypes = [
    HealthDataType.WORKOUT,
    HealthDataType.ACTIVE_ENERGY_BURNED,
    HealthDataType.DISTANCE_DELTA,
  ];

  static final List<HealthDataAccess> runningWritePermissions =
      List<HealthDataAccess>.filled(
    runningWriteTypes.length,
    HealthDataAccess.READ_WRITE,
  );

  static const List<HealthDataType> nutritionWriteTypes = [
    HealthDataType.NUTRITION,
  ];

  static final List<HealthDataAccess> nutritionWritePermissions =
      List<HealthDataAccess>.filled(
    nutritionWriteTypes.length,
    HealthDataAccess.READ_WRITE,
  );

  final Health _health = Health();
  bool _configured = false;

  bool get _isMobilePlatform => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  Future<bool> _ensureConfigured() async {
    if (!_isMobilePlatform) return false;
    if (_configured) return true;
    try {
      await _health.configure();
      _configured = true;
      return true;
    } catch (e) {
      if (kDebugMode) debugPrint('HealthSyncService.configure failed: ${e.runtimeType}');
      return false;
    }
  }

  Future<HealthIntegrationAvailability> checkAvailability() async {
    if (!await _ensureConfigured()) {
      return HealthIntegrationAvailability.unavailable;
    }
    if (Platform.isIOS) return HealthIntegrationAvailability.available;
    try {
      final status = await _health.getHealthConnectSdkStatus();
      switch (status) {
        case HealthConnectSdkStatus.sdkAvailable:
          return HealthIntegrationAvailability.available;
        case HealthConnectSdkStatus.sdkUnavailableProviderUpdateRequired:
          return HealthIntegrationAvailability.needsHealthConnectInstall;
        case HealthConnectSdkStatus.sdkUnavailable:
        case null:
          return HealthIntegrationAvailability.unavailable;
      }
    } catch (e) {
      if (kDebugMode) debugPrint('HealthSyncService.checkAvailability error: ${e.runtimeType}');
      return HealthIntegrationAvailability.unavailable;
    }
  }

  Future<void> installHealthConnect() async {
    if (!_isMobilePlatform || !Platform.isAndroid) return;
    try {
      await _health.installHealthConnect();
    } catch (e) {
      if (kDebugMode) debugPrint('HealthSyncService.installHealthConnect error: ${e.runtimeType}');
    }
  }

  Future<bool> hasPermissions({bool skipAvailabilityCheck = false}) async {
    if (!skipAvailabilityCheck &&
        await checkAvailability() != HealthIntegrationAvailability.available) {
      return false;
    }
    try {
      final bool? granted = await _health.hasPermissions(
        readTypes,
        permissions: readPermissions,
      );
      return granted ?? false;
    } catch (e) {
      if (kDebugMode) debugPrint('HealthSyncService.hasPermissions error: ${e.runtimeType}');
      return false;
    }
  }

  Future<bool> requestPermissions({bool skipAvailabilityCheck = false}) async {
    if (!skipAvailabilityCheck &&
        await checkAvailability() != HealthIntegrationAvailability.available) {
      return false;
    }
    try {
      final bool alreadyGranted = await hasPermissions(skipAvailabilityCheck: true);
      if (alreadyGranted) return true;
      return await _health.requestAuthorization(
        readTypes,
        permissions: readPermissions,
      );
    } catch (e) {
      if (kDebugMode) debugPrint('HealthSyncService.requestPermissions error: ${e.runtimeType}');
      return false;
    }
  }

  Future<void> revokePermissions() async {
    if (!_isMobilePlatform || !Platform.isAndroid) return;
    try {
      await _health.revokePermissions();
    } catch (e) {
      if (kDebugMode) debugPrint('HealthSyncService.revokePermissions error: ${e.runtimeType}');
    }
  }

  Future<bool> openHealthConnectSettings() async {
    if (!_isMobilePlatform || !Platform.isAndroid) return false;
    try {
      final res = await _platformChannel.invokeMethod<bool>(
        'openHealthConnectSettings',
      );
      return res == true;
    } catch (e) {
      if (kDebugMode) debugPrint('HealthSyncService.openHealthConnectSettings error: ${e.runtimeType}');
      return false;
    }
  }

  Future<bool> hasRunningWritePermissions({bool skipAvailabilityCheck = false}) async {
    if (!skipAvailabilityCheck &&
        await checkAvailability() != HealthIntegrationAvailability.available) {
      return false;
    }
    try {
      final bool? granted = await _health.hasPermissions(
        runningWriteTypes,
        permissions: runningWritePermissions,
      );
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestRunningWritePermissions() async {
    if (await checkAvailability() != HealthIntegrationAvailability.available) {
      return false;
    }
    try {
      if (await hasRunningWritePermissions(skipAvailabilityCheck: true)) return true;
      return await _health.requestAuthorization(
        runningWriteTypes,
        permissions: runningWritePermissions,
      );
    } catch (e) {
      if (kDebugMode) debugPrint('HealthSyncService.requestRunningWritePermissions error: ${e.runtimeType}');
      return false;
    }
  }

  /// Export an in-app tracked [RunSession] into Google Health Connect.
  Future<bool> writeRunSessionToHealthConnect(
    RunSession run, {
    bool skipPermissionCheck = false,
  }) async {
    if (run.durationSeconds < 20) return false;
    if (!skipPermissionCheck && !await hasRunningWritePermissions()) return false;
    try {
      final int? calories =
          (run.calories > 0 ? run.calories : run.healthData?.displayCalories);
      final int? distanceMeters =
          run.distanceMeters >= 5 ? run.distanceMeters.round() : null;
      return await _health.writeWorkoutData(
        activityType: HealthWorkoutActivityType.RUNNING,
        start: run.startTime,
        end: run.endTime.isAfter(run.startTime)
            ? run.endTime
            : run.startTime.add(Duration(seconds: math.max(20, run.durationSeconds))),
        totalEnergyBurned: calories,
        totalDistance: distanceMeters,
        title: run.title,
      );
    } catch (e) {
      if (kDebugMode) debugPrint('HealthSyncService.writeRunSessionToHealthConnect error: ${e.runtimeType}');
      return false;
    }
  }

  Future<bool> hasNutritionWritePermissions({
    bool skipAvailabilityCheck = false,
  }) async {
    if (!skipAvailabilityCheck &&
        await checkAvailability() != HealthIntegrationAvailability.available) {
      return false;
    }
    try {
      final bool? granted = await _health.hasPermissions(
        nutritionWriteTypes,
        permissions: nutritionWritePermissions,
      );
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestNutritionWritePermissions() async {
    if (await checkAvailability() != HealthIntegrationAvailability.available) {
      return false;
    }
    try {
      if (await hasNutritionWritePermissions(skipAvailabilityCheck: true)) {
        return true;
      }
      return await _health.requestAuthorization(
        nutritionWriteTypes,
        permissions: nutritionWritePermissions,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint(
          'HealthSyncService.requestNutritionWritePermissions error: ${e.runtimeType}',
        );
      }
      return false;
    }
  }

  static MealType _mapMealType(MealCategory category) => switch (category) {
        MealCategory.breakfast => MealType.BREAKFAST,
        MealCategory.lunch => MealType.LUNCH,
        MealCategory.dinner => MealType.DINNER,
        MealCategory.snack => MealType.SNACK,
      };

  /// Export a logged [FoodLogEntry] (calories + P/C/F) to Google Health Connect.
  /// Uses `clientRecordId: entry.id` to avoid duplicate entries on re-sync.
  Future<bool> writeFoodLogToHealthConnect(
    FoodLogEntry entry, {
    bool skipPermissionCheck = false,
  }) async {
    if (entry.calories <= 0 && entry.protein <= 0) return false;
    if (!skipPermissionCheck && !await hasNutritionWritePermissions()) {
      return false;
    }
    try {
      return await _health.writeMeal(
        mealType: _mapMealType(entry.meal),
        startTime: entry.loggedAt,
        endTime: entry.loggedAt.add(const Duration(minutes: 1)),
        clientRecordId: entry.id,
        clientRecordVersion: entry.loggedAt.millisecondsSinceEpoch.toDouble(),
        name: entry.name,
        caloriesConsumed: entry.calories.toDouble(),
        protein: entry.protein,
        carbohydrates: entry.carbs,
        fatTotal: entry.fat,
        recordingMethod: RecordingMethod.manual,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint(
          'HealthSyncService.writeFoodLogToHealthConnect error: ${e.runtimeType}',
        );
      }
      return false;
    }
  }

  /// Fetch normalized samples from Google Health Connect / HealthKit for `[start, end]`.
  Future<List<HealthSyncSample>> fetchSamples({
    required DateTime start,
    required DateTime end,
    bool skipAvailabilityCheck = false,
  }) async {
    if (!skipAvailabilityCheck &&
        await checkAvailability() != HealthIntegrationAvailability.available) {
      return const [];
    }
    try {
      final List<HealthDataPoint> collected = <HealthDataPoint>[];
      DateTime chunkStart = start;
      const Duration chunkSpan = Duration(days: 7);
      while (chunkStart.isBefore(end)) {
        final DateTime nextEnd = chunkStart.add(chunkSpan);
        final DateTime chunkEnd = nextEnd.isBefore(end) ? nextEnd : end;
        final List<HealthDataPoint> part = await _health
            .getHealthDataFromTypes(
              types: readTypes,
              startTime: chunkStart,
              endTime: chunkEnd,
            )
            .timeout(const Duration(seconds: 30));
        collected.addAll(part);
        chunkStart = chunkEnd;
      }
      final deduped = _health.removeDuplicates(collected);
      return deduped.map(_convertPoint).whereType<HealthSyncSample>().toList();
    } catch (e) {
      if (kDebugMode) debugPrint('HealthSyncService.fetchSamples error: ${e.runtimeType}');
      return const [];
    }
  }

  HealthSyncSample? _convertPoint(HealthDataPoint point) {
    final String sourceLabel = formatSourceName(
      point.sourceName,
      sourceId: point.sourceId,
    );
    switch (point.type) {
      case HealthDataType.HEART_RATE:
        if (point.value is NumericHealthValue) {
          return HealthSyncSample(
            kind: HealthSyncMetricKind.heartRate,
            numericValue: (point.value as NumericHealthValue).numericValue.toDouble(),
            startTime: point.dateFrom,
            endTime: point.dateTo,
            sourceName: sourceLabel,
            sourceId: point.sourceId,
            uuid: point.uuid,
          );
        }
        return null;
      case HealthDataType.ACTIVE_ENERGY_BURNED:
        if (point.value is NumericHealthValue) {
          return HealthSyncSample(
            kind: HealthSyncMetricKind.activeCalories,
            numericValue: (point.value as NumericHealthValue).numericValue.toDouble(),
            startTime: point.dateFrom,
            endTime: point.dateTo,
            sourceName: sourceLabel,
            sourceId: point.sourceId,
            uuid: point.uuid,
          );
        }
        return null;
      case HealthDataType.TOTAL_CALORIES_BURNED:
        if (point.value is NumericHealthValue) {
          return HealthSyncSample(
            kind: HealthSyncMetricKind.totalCalories,
            numericValue: (point.value as NumericHealthValue).numericValue.toDouble(),
            startTime: point.dateFrom,
            endTime: point.dateTo,
            sourceName: sourceLabel,
            sourceId: point.sourceId,
            uuid: point.uuid,
          );
        }
        return null;
      case HealthDataType.STEPS:
        if (point.value is NumericHealthValue) {
          return HealthSyncSample(
            kind: HealthSyncMetricKind.steps,
            numericValue: (point.value as NumericHealthValue).numericValue.toDouble(),
            startTime: point.dateFrom,
            endTime: point.dateTo,
            sourceName: sourceLabel,
            sourceId: point.sourceId,
            uuid: point.uuid,
          );
        }
        return null;
      case HealthDataType.DISTANCE_DELTA:
        if (point.value is NumericHealthValue) {
          return HealthSyncSample(
            kind: HealthSyncMetricKind.distanceMeters,
            numericValue: (point.value as NumericHealthValue).numericValue.toDouble(),
            startTime: point.dateFrom,
            endTime: point.dateTo,
            sourceName: sourceLabel,
            sourceId: point.sourceId,
            uuid: point.uuid,
          );
        }
        return null;
      case HealthDataType.WEIGHT:
        if (point.value is NumericHealthValue) {
          return HealthSyncSample(
            kind: HealthSyncMetricKind.weightKg,
            numericValue: (point.value as NumericHealthValue).numericValue.toDouble(),
            startTime: point.dateFrom,
            endTime: point.dateTo,
            sourceName: sourceLabel,
            sourceId: point.sourceId,
            uuid: point.uuid,
          );
        }
        return null;
      case HealthDataType.HEIGHT:
        if (point.value is NumericHealthValue) {
          return HealthSyncSample(
            kind: HealthSyncMetricKind.heightMeters,
            numericValue: (point.value as NumericHealthValue).numericValue.toDouble(),
            startTime: point.dateFrom,
            endTime: point.dateTo,
            sourceName: sourceLabel,
            sourceId: point.sourceId,
            uuid: point.uuid,
          );
        }
        return null;
      case HealthDataType.WORKOUT:
        if (point.value is WorkoutHealthValue) {
          final w = point.value as WorkoutHealthValue;
          return HealthSyncSample(
            kind: HealthSyncMetricKind.workout,
            numericValue: 0,
            startTime: point.dateFrom,
            endTime: point.dateTo,
            sourceName: sourceLabel,
            sourceId: point.sourceId,
            uuid: point.uuid,
            workoutActivityType: w.workoutActivityType.name,
            workoutCalories: w.totalEnergyBurned?.toDouble(),
            workoutDistanceMeters: w.totalDistance?.toDouble(),
            workoutSteps: w.totalSteps,
          );
        }
        return null;
      default:
        return null;
    }
  }

  /// Build [TodayHealthOverview] from fetched samples inside the current day.
  static TodayHealthOverview buildTodayOverview(
    List<HealthSyncSample> samples, {
    DateTime? referenceNow,
  }) {
    final DateTime now = referenceNow ?? DateTime.now();
    final DateTime startOfDay = DateTime(now.year, now.month, now.day);

    final HealthSessionMetrics dayMetrics = aggregateSessionMetrics(
      samples: samples,
      windowStart: startOfDay,
      windowEnd: now,
    );

    final List<HealthSyncSample> hrToday = samples
        .where((s) =>
            s.kind == HealthSyncMetricKind.heartRate &&
            !s.endTime.isBefore(startOfDay) &&
            s.numericValue >= 30 &&
            s.numericValue <= 240)
        .toList()
      ..sort((a, b) => a.endTime.compareTo(b.endTime));

    final HealthSyncSample? latestHr = hrToday.isNotEmpty ? hrToday.last : null;

    final List<HealthSyncSample> weights = samples
        .where((s) => s.kind == HealthSyncMetricKind.weightKg && s.numericValue > 20)
        .toList()
      ..sort((a, b) => a.endTime.compareTo(b.endTime));

    final List<HealthSyncSample> heights = samples
        .where((s) => s.kind == HealthSyncMetricKind.heightMeters && s.numericValue > 0.5)
        .toList()
      ..sort((a, b) => a.endTime.compareTo(b.endTime));

    final Set<String> sources = <String>{};
    for (final s in samples) {
      if (s.sourceName.trim().isNotEmpty) {
        sources.add(s.sourceName.trim());
      }
    }

    return TodayHealthOverview(
      todaySteps: dayMetrics.steps ?? 0,
      todayActiveCalories: dayMetrics.activeCalories ?? 0,
      latestHeartRate: latestHr?.numericValue.round(),
      latestHeartRateSource: latestHr?.sourceName,
      todayActiveMinutes: dayMetrics.activeMinutes ?? 0,
      latestWeightKg: weights.isNotEmpty ? weights.last.numericValue : null,
      latestHeightCm: heights.isNotEmpty ? heights.last.numericValue * 100.0 : null,
      connectedSources: sources.toList()..sort(),
      fetchedAt: now,
    );
  }

  /// Map raw Health Connect metrics onto a single logged workout or run interval `[windowStart, windowEnd]`.
  static HealthSessionMetrics aggregateSessionMetrics({
    required List<HealthSyncSample> samples,
    required DateTime windowStart,
    required DateTime windowEnd,
  }) {
    final DateTime effectiveEnd = windowEnd.isAfter(windowStart)
        ? windowEnd
        : windowStart.add(const Duration(seconds: 60));

    final int windowMinutes = math.max(
      1,
      (effectiveEnd.difference(windowStart).inSeconds / 60.0).ceil(),
    );
    final DateTime hrStart = windowStart.subtract(const Duration(seconds: 60));
    final DateTime hrEnd = effectiveEnd.add(const Duration(seconds: 60));
    final DateTime workoutSearchStart = windowStart.subtract(const Duration(minutes: 5));
    final DateTime workoutSearchEnd = effectiveEnd.add(const Duration(minutes: 5));

    // Track frequency of wearable sources contributing data to this session.
    final Map<String, int> sourceWeights = <String, int>{};
    void recordSource(String source, {int weight = 1}) {
      final clean = source.trim();
      if (clean.isEmpty) return;
      sourceWeights[clean] = (sourceWeights[clean] ?? 0) + weight;
    }

    // 1. Heart Rate samples + 24-point sparkline downsampling
    final List<HealthSyncSample> hrSamples = samples
        .where((s) =>
            s.kind == HealthSyncMetricKind.heartRate &&
            !s.endTime.isBefore(hrStart) &&
            !s.startTime.isAfter(hrEnd) &&
            s.numericValue >= 30 &&
            s.numericValue <= 240)
        .toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));

    int? avgHr;
    int? minHr;
    int? maxHr;
    List<int> compactedHr = const [];
    if (hrSamples.isNotEmpty) {
      double hrSum = 0;
      int lo = 999;
      int hi = 0;
      for (final s in hrSamples) {
        final int bpm = s.numericValue.round();
        hrSum += bpm;
        if (bpm < lo) lo = bpm;
        if (bpm > hi) hi = bpm;
        recordSource(s.sourceName, weight: 2);
      }
      avgHr = (hrSum / hrSamples.length).round();
      minHr = lo;
      maxHr = hi;

      if (hrSamples.length <= 24) {
        compactedHr = hrSamples.map((e) => e.numericValue.round()).toList();
      } else {
        compactedHr = List<int>.generate(24, (i) {
          final int idx = ((i * (hrSamples.length - 1)) / 23).round();
          return hrSamples[idx].numericValue.round();
        });
      }
    }

    // 2. Time-weighted overlap sum for interval-based numeric series
    double overlapSum(HealthSyncMetricKind kind) {
      double total = 0.0;
      for (final s in samples) {
        if (s.kind != kind) continue;
        final int durMs = s.endTime.difference(s.startTime).inMilliseconds;
        if (durMs <= 0) {
          if (!s.startTime.isBefore(windowStart) && !s.startTime.isAfter(effectiveEnd)) {
            total += s.numericValue;
            recordSource(s.sourceName);
          }
        } else {
          final DateTime oStart =
              s.startTime.isAfter(windowStart) ? s.startTime : windowStart;
          final DateTime oEnd =
              s.endTime.isBefore(effectiveEnd) ? s.endTime : effectiveEnd;
          final int overlapMs = oEnd.difference(oStart).inMilliseconds;
          if (overlapMs > 0) {
            total += s.numericValue * (overlapMs / durMs);
            recordSource(s.sourceName);
          }
        }
      }
      return total;
    }

    final double activeCalRaw = overlapSum(HealthSyncMetricKind.activeCalories);
    final double totalCalRaw = overlapSum(HealthSyncMetricKind.totalCalories);
    final double stepsRaw = overlapSum(HealthSyncMetricKind.steps);
    final double distRaw = overlapSum(HealthSyncMetricKind.distanceMeters);

    // 3. Overlapping Health Connect WORKOUT sessions (for watch activity label & workout totals)
    final List<HealthSyncSample> matchedWorkouts = samples
        .where((s) =>
            s.kind == HealthSyncMetricKind.workout &&
            !s.endTime.isBefore(workoutSearchStart) &&
            !s.startTime.isAfter(workoutSearchEnd))
        .toList();

    double workoutCaloriesSum = 0.0;
    double workoutDistSum = 0.0;
    int workoutStepsSum = 0;
    String? activityTypeLabel;
    final List<HealthTimeWindow> workoutRanges = <HealthTimeWindow>[];

    for (final w in matchedWorkouts) {
      recordSource(w.sourceName, weight: 5);
      activityTypeLabel ??= formatWorkoutActivityType(w.workoutActivityType);
      if (w.workoutCalories != null && w.workoutCalories! > 0) {
        workoutCaloriesSum += w.workoutCalories!;
      }
      if (w.workoutDistanceMeters != null && w.workoutDistanceMeters! > 0) {
        workoutDistSum += w.workoutDistanceMeters!;
      }
      if (w.workoutSteps != null && w.workoutSteps! > 0) {
        workoutStepsSum += w.workoutSteps!;
      }
      final DateTime cStart = w.startTime.isAfter(windowStart) ? w.startTime : windowStart;
      final DateTime cEnd = w.endTime.isBefore(effectiveEnd) ? w.endTime : effectiveEnd;
      if (cEnd.isAfter(cStart)) {
        workoutRanges.add(HealthTimeWindow(start: cStart, end: cEnd));
      }
    }

    final int? activeCalories = activeCalRaw > 0.5
        ? activeCalRaw.round()
        : (workoutCaloriesSum > 0.5 ? workoutCaloriesSum.round() : null);
    final int? totalCalories = totalCalRaw > 0.5 ? totalCalRaw.round() : null;
    final int? steps = stepsRaw >= 1
        ? stepsRaw.round()
        : (workoutStepsSum > 0 ? workoutStepsSum : null);
    final double? distanceMeters = distRaw > 1.0
        ? distRaw
        : (workoutDistSum > 1.0 ? workoutDistSum : null);

    // 4. Derive active minutes accurately from merged workout intervals or active 1-min telemetry buckets
    int? activeMinutes;
    if (workoutRanges.isNotEmpty) {
      workoutRanges.sort((a, b) => a.start.compareTo(b.start));
      final List<HealthTimeWindow> merged = <HealthTimeWindow>[workoutRanges.first];
      for (int i = 1; i < workoutRanges.length; i++) {
        final HealthTimeWindow last = merged.last;
        final HealthTimeWindow cur = workoutRanges[i];
        if (!cur.start.isAfter(last.end)) {
          merged[merged.length - 1] = HealthTimeWindow(
            start: last.start,
            end: cur.end.isAfter(last.end) ? cur.end : last.end,
          );
        } else {
          merged.add(cur);
        }
      }
      final int mergedSec = merged.fold<int>(
        0,
        (sum, r) => sum + r.end.difference(r.start).inSeconds,
      );
      if (mergedSec > 0) {
        activeMinutes = math.max(1, (mergedSec / 60.0).round()).clamp(1, windowMinutes);
      }
    }

    if (activeMinutes == null) {
      // Single O(samples) pass accumulating per-minute telemetry buckets instead of O(600 * N).
      final int bucketCount = math.min(windowMinutes, 600);
      final int windowStartMs = windowStart.millisecondsSinceEpoch;
      final int effectiveEndMs = effectiveEnd.millisecondsSinceEpoch;
      final List<bool> hrActive = List<bool>.filled(bucketCount, false);
      final List<double> calPerMin = List<double>.filled(bucketCount, 0.0);
      final List<double> stepsPerMin = List<double>.filled(bucketCount, 0.0);

      for (final s in hrSamples) {
        if (s.numericValue < 90) continue;
        final int sStartMs = s.startTime.millisecondsSinceEpoch;
        final int sEndMs = s.endTime.millisecondsSinceEpoch;
        if (sEndMs < windowStartMs || sStartMs > effectiveEndMs) continue;
        final int firstB = ((sStartMs - windowStartMs) / 60000.0).floor().clamp(0, bucketCount - 1);
        final int lastB = ((sEndMs - windowStartMs) / 60000.0).floor().clamp(0, bucketCount - 1);
        for (int b = firstB; b <= lastB; b++) {
          hrActive[b] = true;
        }
      }

      for (final s in samples) {
        if (s.kind != HealthSyncMetricKind.activeCalories &&
            s.kind != HealthSyncMetricKind.steps) {
          continue;
        }
        final int sStartMs = s.startTime.millisecondsSinceEpoch;
        final int sEndMs = s.endTime.millisecondsSinceEpoch;
        if (sEndMs < windowStartMs || sStartMs >= effectiveEndMs) continue;
        final int durMs = sEndMs - sStartMs;
        final int firstB = ((sStartMs - windowStartMs) / 60000.0).floor().clamp(0, bucketCount - 1);
        final int lastB = ((sEndMs - windowStartMs) / 60000.0).floor().clamp(0, bucketCount - 1);
        if (durMs <= 0) {
          if (s.kind == HealthSyncMetricKind.activeCalories) {
            calPerMin[firstB] += s.numericValue;
          } else {
            stepsPerMin[firstB] += s.numericValue;
          }
          continue;
        }
        for (int b = firstB; b <= lastB; b++) {
          if (hrActive[b]) continue;
          final int bStartMs = windowStartMs + b * 60000;
          final int bEndMs = b == bucketCount - 1 ? effectiveEndMs : bStartMs + 60000;
          final int oS = sStartMs > bStartMs ? sStartMs : bStartMs;
          final int oE = sEndMs < bEndMs ? sEndMs : bEndMs;
          final int oMs = oE - oS;
          if (oMs > 0) {
            final double fraction = oMs / durMs;
            if (s.kind == HealthSyncMetricKind.activeCalories) {
              calPerMin[b] += s.numericValue * fraction;
            } else {
              stepsPerMin[b] += s.numericValue * fraction;
            }
          }
        }
      }

      int activeBuckets = 0;
      for (int b = 0; b < bucketCount; b++) {
        if (hrActive[b] || calPerMin[b] >= 1.5 || stepsPerMin[b] >= 25) {
          activeBuckets++;
        }
      }
      if (activeBuckets > 0) {
        activeMinutes = activeBuckets;
      } else if ((activeCalories != null && activeCalories >= 5) ||
          (avgHr != null && avgHr >= 80)) {
        activeMinutes = 1;
      }
    }

    String? bestSource;
    if (sourceWeights.isNotEmpty) {
      bestSource = sourceWeights.entries
          .reduce((a, b) => a.value >= b.value ? a : b)
          .key;
    }

    return HealthSessionMetrics(
      avgHeartRate: avgHr,
      minHeartRate: minHr,
      maxHeartRate: maxHr,
      heartRateSamples: compactedHr,
      activeCalories: activeCalories,
      totalCalories: totalCalories,
      activeMinutes: activeMinutes,
      steps: steps,
      distanceMeters: distanceMeters,
      sourceName: bestSource,
      activityType: activityTypeLabel,
      syncedAt: DateTime.now(),
    );
  }

  static bool isRunningActivityType(String? rawType) {
    if (rawType == null) return false;
    final clean = rawType.trim().toUpperCase();
    return clean == 'RUNNING' ||
        clean == 'RUNNING_TREADMILL' ||
        clean == 'WALKING' ||
        clean == 'WALKING_TREADMILL' ||
        clean == 'HIKING' ||
        clean == 'TRACK_AND_FIELD';
  }

  /// Build importable smartwatch runs from running-category `WORKOUT` records
  /// in [samples] that do not overlap any window in [existingRunWindows].
  static List<RunSession> extractUnmatchedWatchRuns({
    required List<HealthSyncSample> samples,
    required List<HealthTimeWindow> existingRunWindows,
  }) {
    final List<RunSession> results = <RunSession>[];
    final List<HealthSyncSample> runWorkouts = samples
        .where((s) =>
            s.kind == HealthSyncMetricKind.workout &&
            isRunningActivityType(s.workoutActivityType) &&
            s.endTime.difference(s.startTime).inSeconds >= 30)
        .toList()
      ..sort((a, b) => b.startTime.compareTo(a.startTime));

    for (final w in runWorkouts) {
      final bool overlaps = existingRunWindows.any((win) {
        final DateTime padStart = win.start.subtract(const Duration(minutes: 5));
        final DateTime padEnd = win.end.add(const Duration(minutes: 5));
        return !w.endTime.isBefore(padStart) && !w.startTime.isAfter(padEnd);
      });
      if (overlaps) continue;

      final HealthSessionMetrics metrics = aggregateSessionMetrics(
        samples: samples,
        windowStart: w.startTime,
        windowEnd: w.endTime,
      );
      final String idSeed = (w.uuid != null && w.uuid!.isNotEmpty)
          ? w.uuid!
          : '${w.startTime.millisecondsSinceEpoch}_${w.endTime.millisecondsSinceEpoch}';
      final double distM =
          metrics.distanceMeters ?? w.workoutDistanceMeters ?? 0.0;
      final int kcal =
          metrics.displayCalories ?? w.workoutCalories?.round() ?? 0;

      results.add(
        RunSession(
          id: 'hc_run_$idSeed',
          title: formatWorkoutActivityType(w.workoutActivityType) ?? 'Watch Run',
          startTime: w.startTime,
          endTime: w.endTime,
          durationSeconds: math.max(1, w.endTime.difference(w.startTime).inSeconds),
          distanceMeters: distM,
          calories: kcal,
          usedGps: distM >= 5.0,
          routePoints: const [],
          locationLabel: metrics.sourceName ?? w.sourceName,
          healthData: metrics,
        ),
      );
    }
    return results;
  }

  /// Build importable smartwatch workout candidates from non-running `WORKOUT` records in [samples]
  /// that do not overlap any session in [existingSessionWindows].
  static List<WatchWorkoutCandidate> extractUnmatchedWatchWorkouts({
    required List<HealthSyncSample> samples,
    required List<HealthTimeWindow> existingSessionWindows,
  }) {
    final List<WatchWorkoutCandidate> results = <WatchWorkoutCandidate>[];
    final List<HealthSyncSample> workouts = samples
        .where((s) =>
            s.kind == HealthSyncMetricKind.workout &&
            !isRunningActivityType(s.workoutActivityType) &&
            s.endTime.difference(s.startTime).inSeconds >= 60)
        .toList()
      ..sort((a, b) => b.startTime.compareTo(a.startTime));

    for (final w in workouts) {
      final bool overlapsExisting = existingSessionWindows.any((win) {
        final DateTime padStart = win.start.subtract(const Duration(minutes: 5));
        final DateTime padEnd = win.end.add(const Duration(minutes: 5));
        return !w.endTime.isBefore(padStart) && !w.startTime.isAfter(padEnd);
      });
      if (overlapsExisting) continue;

      final HealthSessionMetrics metrics = aggregateSessionMetrics(
        samples: samples,
        windowStart: w.startTime,
        windowEnd: w.endTime,
      );
      final String idSeed = (w.uuid != null && w.uuid!.isNotEmpty)
          ? w.uuid!
          : '${w.startTime.millisecondsSinceEpoch}_${w.endTime.millisecondsSinceEpoch}';

      results.add(
        WatchWorkoutCandidate(
          id: 'hc_$idSeed',
          activityTitle:
              formatWorkoutActivityType(w.workoutActivityType) ?? 'Watch Workout',
          startTime: w.startTime,
          endTime: w.endTime,
          metrics: metrics,
        ),
      );
    }
    return results;
  }

  static String formatSourceName(String rawName, {String? sourceId}) {
    final String probe = '${rawName.trim()} ${sourceId?.trim() ?? ''}'.toLowerCase();
    if (probe.contains('shealth') || probe.contains('samsung')) {
      return probe.contains('wear') ? 'Galaxy Watch' : 'Samsung Health';
    }
    if (probe.contains('fitbit')) return 'Fitbit';
    if (probe.contains('garmin')) return 'Garmin Connect';
    if (probe.contains('strava')) return 'Strava';
    if (probe.contains('google.android.apps.fitness') || probe.contains('google fit')) {
      return 'Google Fit';
    }
    if (probe.contains('wearable') || probe.contains('wear os')) return 'Wear OS';
    if (probe.contains('polar')) return 'Polar Flow';
    if (probe.contains('suunto')) return 'Suunto';
    if (probe.contains('whoop')) return 'WHOOP';
    if (probe.contains('ouraring') || probe.contains('oura')) return 'Oura Ring';
    if (probe.contains('huami') || probe.contains('zepp') || probe.contains('xiaomi')) {
      return 'Zepp / Mi Fitness';
    }
    if (probe.contains('huawei')) return 'Huawei Health';
    if (probe.contains('apple') && probe.contains('watch')) return 'Apple Watch';

    final String trimmed = rawName.trim();
    if (trimmed.isNotEmpty && !trimmed.contains('.')) {
      return trimmed;
    }
    final String candidate = trimmed.isNotEmpty ? trimmed : (sourceId ?? '').trim();
    if (candidate.contains('.')) {
      final parts = candidate.split('.').where((p) => p.isNotEmpty).toList();
      if (parts.isNotEmpty) {
        final String tail = parts.last;
        return tail[0].toUpperCase() + tail.substring(1);
      }
    }
    return trimmed.isNotEmpty ? trimmed : 'Health Connect';
  }

  static String? formatWorkoutActivityType(String? rawType) {
    if (rawType == null || rawType.trim().isEmpty) return null;
    final clean = rawType.trim().toUpperCase();
    switch (clean) {
      case 'TRADITIONAL_STRENGTH_TRAINING':
      case 'STRENGTH_TRAINING':
        return 'Strength Training';
      case 'WEIGHTLIFTING':
        return 'Weightlifting';
      case 'HIGH_INTENSITY_INTERVAL_TRAINING':
        return 'HIIT';
      case 'RUNNING':
        return 'Running';
      case 'RUNNING_TREADMILL':
        return 'Treadmill Run';
      case 'WALKING':
        return 'Walking';
      case 'BIKING':
      case 'BIKING_STATIONARY':
        return 'Cycling';
      case 'CALISTHENICS':
        return 'Calisthenics';
      case 'OTHER':
        return 'Workout';
      default:
        return clean
            .split('_')
            .where((w) => w.isNotEmpty)
            .map((w) => w[0] + w.substring(1).toLowerCase())
            .join(' ');
    }
  }
}

/// Lightweight immutable range helper compatible with pure Dart tests.
class HealthTimeWindow {
  final DateTime start;
  final DateTime end;
  const HealthTimeWindow({required this.start, required this.end});
}
