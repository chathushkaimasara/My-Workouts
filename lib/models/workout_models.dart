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

class WorkoutSession {
  final String id;
  final String dayId;
  final String dayName;
  final DateTime startTime;
  DateTime? endTime;

  WorkoutSession({
    required this.id,
    required this.dayId,
    required this.dayName,
    required this.startTime,
    this.endTime,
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
  };

  factory WorkoutSession.fromJson(Map<String, dynamic> json) => WorkoutSession(
    id: json['id'],
    dayId: json['dayId'],
    dayName: json['dayName'],
    startTime: DateTime.parse(json['startTime']),
    endTime: json['endTime'] != null ? DateTime.parse(json['endTime']) : null,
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