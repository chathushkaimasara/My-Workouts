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

    if (json.containsKey('sets') && json['sets'] is int) {
      // New format
      parsedSets = json['sets'];
      parsedReps = json['reps'] is int ? json['reps'] : 10;
      parsedRpe = json['rpe'];
    } else if (json['reps'] is String) {
      // Old format migration
      String oldReps = json['reps'] ?? '3';
      if (oldReps.contains(' • RPE ')) {
        var parts = oldReps.split(' • RPE ');
        parsedRpe = parts.length > 1 ? parts[1].trim() : null;
        oldReps = parts[0].trim();
      }
      // Try to parse the reps number
      parsedReps = int.tryParse(oldReps) ?? 10;
      parsedSets = 3; // Default sets for migrated data
    } else if (json['reps'] is int) {
      parsedReps = json['reps'];
    }

    return WorkoutItem(
      id: json['id'], 
      name: json['name'], 
      sets: parsedSets,
      reps: parsedReps,
      rpe: parsedRpe,
      isCompleted: json['isCompleted'] ?? false,
      isDivider: json['isDivider'] ?? false,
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
    var list = json['workouts'] as List? ?? [];
    List<WorkoutItem> workoutList = list.map((i) => WorkoutItem.fromJson(i)).toList();
    return WorkoutDay(
      id: json['id'], 
      name: json['name'], 
      imagePath: json['imagePath'], 
      isPinned: json['isPinned'] ?? false,
      workouts: workoutList,
      scheduledDays: json['scheduledDays'] != null 
        ? List<int>.from(json['scheduledDays']) 
        : [],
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

  factory WeightRecord.fromJson(Map<String, dynamic> json) => WeightRecord(
    date: DateTime.parse(json['date']),
    weight: json['weight'].toDouble(),
    unit: json['unit'] ?? 'lbs', 
    reps: json['reps'] ?? 1, // Safely loads old backups
  );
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

  factory HealthSessionMetrics.fromJson(Map<String, dynamic> json) =>
      HealthSessionMetrics(
        avgHeartRate: (json['avgHeartRate'] as num?)?.toInt(),
        minHeartRate: (json['minHeartRate'] as num?)?.toInt(),
        maxHeartRate: (json['maxHeartRate'] as num?)?.toInt(),
        heartRateSamples: (json['heartRateSamples'] as List? ?? [])
            .map((e) => (e as num).toInt())
            .toList(),
        activeCalories: (json['activeCalories'] as num?)?.toInt(),
        totalCalories: (json['totalCalories'] as num?)?.toInt(),
        activeMinutes: (json['activeMinutes'] as num?)?.toInt(),
        steps: (json['steps'] as num?)?.toInt(),
        distanceMeters: (json['distanceMeters'] as num?)?.toDouble(),
        sourceName: json['sourceName']?.toString(),
        activityType: json['activityType']?.toString(),
        syncedAt: json['syncedAt'] != null
            ? DateTime.parse(json['syncedAt'].toString())
            : DateTime.now(),
      );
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

  factory WorkoutSession.fromJson(Map<String, dynamic> json) => WorkoutSession(
        id: json['id'],
        dayId: json['dayId'],
        dayName: json['dayName'],
        startTime: DateTime.parse(json['startTime']),
        endTime:
            json['endTime'] != null ? DateTime.parse(json['endTime']) : null,
        healthData: json['healthData'] is Map
            ? HealthSessionMetrics.fromJson(
                Map<String, dynamic>.from(json['healthData'] as Map),
              )
            : null,
      );
}

class MeasurementCategory {
  final String name;
  final String unit;

  MeasurementCategory({required this.name, this.unit = 'cm'});

  Map<String, dynamic> toJson() => {'name': name, 'unit': unit};

  factory MeasurementCategory.fromJson(Map<String, dynamic> json) =>
    MeasurementCategory(name: json['name'], unit: json['unit'] ?? 'cm');
}

class MeasurementRecord {
  final DateTime date;
  final double value;

  MeasurementRecord({required this.date, required this.value});

  Map<String, dynamic> toJson() => {
    'date': date.toIso8601String(),
    'value': value,
  };

  factory MeasurementRecord.fromJson(Map<String, dynamic> json) =>
    MeasurementRecord(
      date: DateTime.parse(json['date']),
      value: json['value'].toDouble(),
    );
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

  factory RunPoint.fromJson(Map<String, dynamic> json) => RunPoint(
        lat: (json['lat'] as num).toDouble(),
        lng: (json['lng'] as num).toDouble(),
        timestamp: json['timestamp'] is int
            ? DateTime.fromMillisecondsSinceEpoch(json['timestamp'] as int)
            : DateTime.parse(json['timestamp'].toString()),
        altitude: (json['altitude'] as num?)?.toDouble(),
        speedMps: (json['speedMps'] as num?)?.toDouble(),
      );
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

  factory RunSession.fromJson(Map<String, dynamic> json) => RunSession(
        id: json['id']?.toString() ?? DateTime.now().millisecondsSinceEpoch.toString(),
        title: json['title']?.toString() ?? 'Outdoor Run',
        startTime: DateTime.parse(json['startTime'].toString()),
        endTime: DateTime.parse(json['endTime'].toString()),
        durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 0,
        distanceMeters: (json['distanceMeters'] as num?)?.toDouble() ?? 0.0,
        calories: (json['calories'] as num?)?.toInt() ?? 0,
        usedGps: json['usedGps'] as bool? ?? false,
        routePoints: (json['routePoints'] as List? ?? [])
            .map((p) => RunPoint.fromJson(Map<String, dynamic>.from(p as Map)))
            .toList(),
        locationLabel: json['locationLabel']?.toString(),
        healthData: json['healthData'] is Map
            ? HealthSessionMetrics.fromJson(
                Map<String, dynamic>.from(json['healthData'] as Map),
              )
            : null,
      );
}
