class WorkoutItem {
  String id;
  String name;
  int sets;
  int reps;
  String? rpe;
  bool isCompleted;
  bool isDivider;

  WorkoutItem({
    required this.id, 
    required this.name, 
    this.sets = 3,
    this.reps = 10,
    this.rpe,
    this.isCompleted = false,
    this.isDivider = false,
  });

  /// Display string like "3 × 12" or "3 × 12 • RPE 8"
  String get displayReps {
    if (isDivider) return '';
    String base = '$sets × $reps';
    if (rpe != null && rpe!.isNotEmpty) {
      base += ' • RPE $rpe';
    }
    return base;
  }

  /// For sharing text
  String get shareText {
    if (isDivider) return '';
    String base = '${sets}x$reps';
    if (rpe != null && rpe!.isNotEmpty) base += ' RPE $rpe';
    return base;
  }

  Map<String, dynamic> toJson() => {
    'id': id, 
    'name': name, 
    'sets': sets,
    'reps': reps,
    'rpe': rpe,
    'isCompleted': isCompleted,
    'isDivider': isDivider,
  };

  factory WorkoutItem.fromJson(Map<String, dynamic> json) {
    // Migration: handle old format where 'reps' was a string like "8" or "8 • RPE 7"
    int parsedSets = 3;
    int parsedReps = 10;
    String? parsedRpe;

    final rawSets = json['sets'];
    final rawReps = json['reps'];
    if (rawSets is num && rawSets.isFinite) {
      parsedSets = rawSets.toInt().clamp(1, 100);
      parsedReps = (rawReps is num && rawReps.isFinite) ? rawReps.toInt().clamp(1, 1000) : 10;
      parsedRpe = json['rpe']?.toString();
    } else if (rawReps is String) {
      String oldReps = rawReps;
      if (oldReps.contains(' • RPE ')) {
        final parts = oldReps.split(' • RPE ');
        parsedRpe = parts.length > 1 ? parts[1].trim() : null;
        oldReps = parts[0].trim();
      }
      parsedReps = (int.tryParse(oldReps) ?? 10).clamp(1, 1000);
      parsedSets = 3;
    } else if (rawReps is num && rawReps.isFinite) {
      parsedReps = rawReps.toInt().clamp(1, 1000);
    }

    final rawId = json['id']?.toString();
    final rawName = json['name']?.toString();
    return WorkoutItem(
      id: (rawId != null && rawId.isNotEmpty)
          ? rawId
          : DateTime.now().microsecondsSinceEpoch.toString(),
      name: rawName ?? 'Exercise',
      sets: parsedSets,
      reps: parsedReps,
      rpe: parsedRpe,
      isCompleted: json['isCompleted'] is bool ? json['isCompleted'] as bool : false,
      isDivider: json['isDivider'] is bool ? json['isDivider'] as bool : false,
    );
  }
}

class WorkoutDay {
  String id;
  String name;
  String? imagePath;
  bool isPinned; 
  List<WorkoutItem> workouts;
  List<int> scheduledDays; // 1=Mon, 2=Tue, ..., 7=Sun (matches DateTime.weekday)

  WorkoutDay({
    required this.id, 
    required this.name, 
    this.imagePath,
    this.isPinned = false,
    required this.workouts,
    this.scheduledDays = const [],
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'imagePath': imagePath,
    'isPinned': isPinned,
    'workouts': workouts.map((w) => w.toJson()).toList(),
    'scheduledDays': scheduledDays,
  };

  factory WorkoutDay.fromJson(Map<String, dynamic> json) {
    final rawList = json['workouts'] is List ? json['workouts'] as List : const [];
    final List<WorkoutItem> workoutList = rawList
        .whereType<Map>()
        .map((i) => WorkoutItem.fromJson(Map<String, dynamic>.from(i)))
        .toList();
    final rawScheduled = json['scheduledDays'] is List ? json['scheduledDays'] as List : const [];
    final List<int> validDays = rawScheduled
        .whereType<num>()
        .where((d) => d.isFinite)
        .map((d) => d.toInt())
        .where((d) => d >= 1 && d <= 7)
        .toSet()
        .toList()
      ..sort();
    final rawId = json['id']?.toString();
    final rawName = json['name']?.toString();
    return WorkoutDay(
      id: (rawId != null && rawId.isNotEmpty)
          ? rawId
          : DateTime.now().microsecondsSinceEpoch.toString(),
      name: rawName ?? 'Workout',
      imagePath: json['imagePath'] is String ? json['imagePath'] as String : null,
      isPinned: json['isPinned'] is bool ? json['isPinned'] as bool : false,
      workouts: workoutList,
      scheduledDays: validDays,
    );
  }
}

class WeightRecord {
  final DateTime date;
  final double weight;
  final String unit; 
  final int reps; // For 1RM calculation

  WeightRecord({
    required this.date,
    required this.weight,
    this.unit = 'lbs', 
    this.reps = 1, // Fallback for old data
  });

  Map<String, dynamic> toJson() => {
    'date': date.toIso8601String(),
    'weight': weight,
    'unit': unit, 
    'reps': reps,
  };

  factory WeightRecord.fromJson(Map<String, dynamic> json) {
    final rawWeight = json['weight'];
    final double w = (rawWeight is num && rawWeight.isFinite) ? rawWeight.toDouble() : 0.0;
    final rawReps = json['reps'];
    final int r = (rawReps is num && rawReps.isFinite) ? rawReps.toInt().clamp(1, 1000) : 1;
    final parsedDate = DateTime.tryParse(json['date']?.toString() ?? '') ?? DateTime.now();
    return WeightRecord(
      date: parsedDate,
      weight: w.clamp(0.0, 2000.0).toDouble(),
      unit: json['unit'] is String ? json['unit'] as String : 'lbs',
      reps: r,
    );
  }
}

class HealthSessionMetrics {
  final int? avgHeartRate;
  final int? minHeartRate;
  final int? maxHeartRate;
  final List<int> heartRateSamples;
  final int? activeCalories;
  final int? totalCalories;
  final int? activeMinutes;
  final int? steps;
  final double? distanceMeters;
  final String? sourceName;
  final String? activityType;
  final DateTime syncedAt;

  HealthSessionMetrics({
    this.avgHeartRate,
    this.minHeartRate,
    this.maxHeartRate,
    this.heartRateSamples = const [],
    this.activeCalories,
    this.totalCalories,
    this.activeMinutes,
    this.steps,
    this.distanceMeters,
    this.sourceName,
    this.activityType,
    DateTime? syncedAt,
  }) : syncedAt = syncedAt ?? DateTime.now();

  bool get hasMetrics =>
      avgHeartRate != null ||
      activeCalories != null ||
      totalCalories != null ||
      activeMinutes != null ||
      steps != null ||
      (distanceMeters != null && distanceMeters! > 0);

  int? get displayCalories => activeCalories ?? totalCalories;

  Map<String, dynamic> toJson() => {
        if (avgHeartRate != null) 'avgHeartRate': avgHeartRate,
        if (minHeartRate != null) 'minHeartRate': minHeartRate,
        if (maxHeartRate != null) 'maxHeartRate': maxHeartRate,
        if (heartRateSamples.isNotEmpty) 'heartRateSamples': heartRateSamples,
        if (activeCalories != null) 'activeCalories': activeCalories,
        if (totalCalories != null) 'totalCalories': totalCalories,
        if (activeMinutes != null) 'activeMinutes': activeMinutes,
        if (steps != null) 'steps': steps,
        if (distanceMeters != null) 'distanceMeters': distanceMeters,
        if (sourceName != null) 'sourceName': sourceName,
        if (activityType != null) 'activityType': activityType,
        'syncedAt': syncedAt.toIso8601String(),
      };

  factory HealthSessionMetrics.fromJson(Map<String, dynamic> json) {
    int? safeInt(dynamic v, {int min = 0, int max = 1000000}) =>
        (v is num && v.isFinite) ? v.toInt().clamp(min, max) : null;
    double? safeDouble(dynamic v, {double min = 0.0, double max = 1000000.0}) =>
        (v is num && v.isFinite) ? v.toDouble().clamp(min, max).toDouble() : null;
    final rawSamples = json['heartRateSamples'] is List ? json['heartRateSamples'] as List : const [];
    final samples = rawSamples
        .take(5000)
        .whereType<num>()
        .where((e) => e.isFinite)
        .map((e) => e.toInt().clamp(20, 260))
        .toList();
    return HealthSessionMetrics(
      avgHeartRate: safeInt(json['avgHeartRate'], min: 20, max: 260),
      minHeartRate: safeInt(json['minHeartRate'], min: 20, max: 260),
      maxHeartRate: safeInt(json['maxHeartRate'], min: 20, max: 260),
      heartRateSamples: samples,
      activeCalories: safeInt(json['activeCalories'], max: 100000),
      totalCalories: safeInt(json['totalCalories'], max: 100000),
      activeMinutes: safeInt(json['activeMinutes'], max: 10000),
      steps: safeInt(json['steps'], max: 500000),
      distanceMeters: safeDouble(json['distanceMeters'], max: 500000.0),
      sourceName: json['sourceName']?.toString(),
      activityType: json['activityType']?.toString(),
      syncedAt: DateTime.tryParse(json['syncedAt']?.toString() ?? '') ?? DateTime.now(),
    );
  }
}

class WorkoutSession {
  final String id;
  final String dayId;
  final String dayName;
  final DateTime startTime;
  DateTime? endTime;
  HealthSessionMetrics? healthData;

  WorkoutSession({
    required this.id,
    required this.dayId,
    required this.dayName,
    required this.startTime,
    this.endTime,
    this.healthData,
  });

  Duration get duration {
    final end = endTime ?? DateTime.now();
    return end.difference(startTime);
  }

  String get durationFormatted {
    final d = duration;
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60);
    final seconds = d.inSeconds.remainder(60);
    if (hours > 0) return '${hours}h ${minutes}m';
    if (minutes > 0) return '${minutes}m ${seconds}s';
    return '${seconds}s';
  }

  bool get isActive => endTime == null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'dayId': dayId,
        'dayName': dayName,
        'startTime': startTime.toIso8601String(),
        'endTime': endTime?.toIso8601String(),
        if (healthData != null) 'healthData': healthData!.toJson(),
      };

  factory WorkoutSession.fromJson(Map<String, dynamic> json) {
    final start = DateTime.tryParse(json['startTime']?.toString() ?? '') ?? DateTime.now();
    final rawEnd = json['endTime'];
    final end = rawEnd != null ? DateTime.tryParse(rawEnd.toString()) : null;
    final rawId = json['id']?.toString();
    return WorkoutSession(
      id: (rawId != null && rawId.isNotEmpty)
          ? rawId
          : start.microsecondsSinceEpoch.toString(),
      dayId: json['dayId']?.toString() ?? '',
      dayName: json['dayName']?.toString() ?? 'Workout',
      startTime: start,
      endTime: end,
      healthData: json['healthData'] is Map
          ? HealthSessionMetrics.fromJson(
              Map<String, dynamic>.from(json['healthData'] as Map),
            )
          : null,
    );
  }
}

class MeasurementCategory {
  final String name;
  final String unit;

  MeasurementCategory({required this.name, this.unit = 'cm'});

  Map<String, dynamic> toJson() => {'name': name, 'unit': unit};

  factory MeasurementCategory.fromJson(Map<String, dynamic> json) =>
    MeasurementCategory(
      name: json['name']?.toString() ?? 'Measurement',
      unit: json['unit'] is String ? json['unit'] as String : 'cm',
    );
}

class MeasurementRecord {
  final DateTime date;
  final double value;

  MeasurementRecord({required this.date, required this.value});

  Map<String, dynamic> toJson() => {
    'date': date.toIso8601String(),
    'value': value,
  };

  factory MeasurementRecord.fromJson(Map<String, dynamic> json) {
    final rawVal = json['value'];
    final double val = (rawVal is num && rawVal.isFinite) ? rawVal.toDouble() : 0.0;
    return MeasurementRecord(
      date: DateTime.tryParse(json['date']?.toString() ?? '') ?? DateTime.now(),
      value: val.clamp(0.0, 10000.0).toDouble(),
    );
  }
}

/// Static exercise database entry
class ExerciseInfo {
  final String name;
  final String category;
  final String muscleGroups;
  final String description;
  final String? imageUrl;

  const ExerciseInfo({
    required this.name,
    required this.category,
    required this.muscleGroups,
    required this.description,
    this.imageUrl,
  });
}

class RunPoint {
  final double lat;
  final double lng;
  final DateTime timestamp;
  final double? altitude;
  final double? speedMps;

  const RunPoint({
    required this.lat,
    required this.lng,
    required this.timestamp,
    this.altitude,
    this.speedMps,
  });

  Map<String, dynamic> toJson() => {
        'lat': lat,
        'lng': lng,
        'timestamp': timestamp.toIso8601String(),
        if (altitude != null) 'altitude': altitude,
        if (speedMps != null) 'speedMps': speedMps,
      };

  factory RunPoint.fromJson(Map<String, dynamic> json) {
    final rawLat = json['lat'];
    final rawLng = json['lng'];
    final double lat = (rawLat is num && rawLat.isFinite) ? rawLat.toDouble().clamp(-90.0, 90.0).toDouble() : 0.0;
    final double lng = (rawLng is num && rawLng.isFinite) ? rawLng.toDouble().clamp(-180.0, 180.0).toDouble() : 0.0;
    final rawAlt = json['altitude'];
    final rawSpd = json['speedMps'];
    final ts = json['timestamp'] is int
        ? DateTime.fromMillisecondsSinceEpoch(json['timestamp'] as int)
        : (DateTime.tryParse(json['timestamp']?.toString() ?? '') ?? DateTime.now());
    return RunPoint(
      lat: lat,
      lng: lng,
      timestamp: ts,
      altitude: (rawAlt is num && rawAlt.isFinite) ? rawAlt.toDouble() : null,
      speedMps: (rawSpd is num && rawSpd.isFinite) ? rawSpd.toDouble().clamp(0.0, 100.0).toDouble() : null,
    );
  }
}

class RunSession {
  final String id;
  final String title;
  final DateTime startTime;
  final DateTime endTime;
  final int durationSeconds;
  final double distanceMeters;
  final int calories;
  final bool usedGps;
  final List<RunPoint> routePoints;
  final String? locationLabel;
  final HealthSessionMetrics? healthData;

  const RunSession({
    required this.id,
    required this.title,
    required this.startTime,
    required this.endTime,
    required this.durationSeconds,
    required this.distanceMeters,
    required this.calories,
    required this.usedGps,
    required this.routePoints,
    this.locationLabel,
    this.healthData,
  });

  RunSession copyWithHealthData(HealthSessionMetrics? healthData) => RunSession(
        id: id,
        title: title,
        startTime: startTime,
        endTime: endTime,
        durationSeconds: durationSeconds,
        distanceMeters: distanceMeters,
        calories: calories,
        usedGps: usedGps,
        routePoints: routePoints,
        locationLabel: locationLabel,
        healthData: healthData,
      );

  double get distanceKm => distanceMeters / 1000.0;
  double get distanceMiles => distanceMeters / 1609.344;

  double get avgPaceSecondsPerKm =>
      distanceKm >= 0.02 ? durationSeconds / distanceKm : 0.0;

  double get avgPaceSecondsPerMile =>
      distanceMiles >= 0.02 ? durationSeconds / distanceMiles : 0.0;

  String formattedDuration() {
    final h = durationSeconds ~/ 3600;
    final m = (durationSeconds % 3600) ~/ 60;
    final s = durationSeconds % 60;
    if (h > 0) {
      return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  String formattedDistance({bool inMiles = false}) {
    final val = inMiles ? distanceMiles : distanceKm;
    return '${val.toStringAsFixed(2)} ${inMiles ? 'mi' : 'km'}';
  }

  String formattedPace({bool inMiles = false}) {
    final secPerUnit = inMiles ? avgPaceSecondsPerMile : avgPaceSecondsPerKm;
    final unit = inMiles ? 'mi' : 'km';
    if (secPerUnit <= 0) return '--:-- /$unit';
    final total = secPerUnit.round().clamp(0, 5999);
    final mins = total ~/ 60;
    final secs = total % 60;
    return '$mins:${secs.toString().padLeft(2, '0')} /$unit';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'startTime': startTime.toIso8601String(),
        'endTime': endTime.toIso8601String(),
        'durationSeconds': durationSeconds,
        'distanceMeters': distanceMeters,
        'calories': calories,
        'usedGps': usedGps,
        'routePoints': routePoints.map((p) => p.toJson()).toList(),
        if (locationLabel != null) 'locationLabel': locationLabel,
        if (healthData != null) 'healthData': healthData!.toJson(),
      };

  factory RunSession.fromJson(Map<String, dynamic> json) {
    final start = DateTime.tryParse(json['startTime']?.toString() ?? '') ?? DateTime.now();
    final end = DateTime.tryParse(json['endTime']?.toString() ?? '') ?? start;
    final rawDuration = json['durationSeconds'];
    final rawDistance = json['distanceMeters'];
    final rawCalories = json['calories'];
    final rawPoints = json['routePoints'] is List ? json['routePoints'] as List : const [];
    final points = <RunPoint>[];
    for (final p in rawPoints.take(50000)) {
      if (p is! Map) continue;
      final lat = p['lat'];
      final lng = p['lng'];
      if (lat is! num || lng is! num || !lat.isFinite || !lng.isFinite) continue;
      if (lat < -90 || lat > 90 || lng < -180 || lng > 180) continue;
      points.add(RunPoint.fromJson(Map<String, dynamic>.from(p)));
    }
    return RunSession(
      id: json['id']?.toString() ?? DateTime.now().millisecondsSinceEpoch.toString(),
      title: json['title']?.toString() ?? 'Outdoor Run',
      startTime: start,
      endTime: end,
      durationSeconds: (rawDuration is num && rawDuration.isFinite)
          ? rawDuration.toInt().clamp(0, 604800)
          : 0,
      distanceMeters: (rawDistance is num && rawDistance.isFinite)
          ? rawDistance.toDouble().clamp(0.0, 500000.0).toDouble()
          : 0.0,
      calories: (rawCalories is num && rawCalories.isFinite)
          ? rawCalories.toInt().clamp(0, 100000)
          : 0,
      usedGps: json['usedGps'] is bool ? json['usedGps'] as bool : false,
      routePoints: points,
      locationLabel: json['locationLabel']?.toString(),
      healthData: json['healthData'] is Map
          ? HealthSessionMetrics.fromJson(
              Map<String, dynamic>.from(json['healthData'] as Map),
            )
          : null,
    );
  }
}
