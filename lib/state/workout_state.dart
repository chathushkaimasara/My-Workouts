import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/workout_models.dart';
import '../data/home_widget_service.dart';

class AppThemePreset {
  final String id;
  final String name;
  final List<Color> colors; 

  const AppThemePreset({required this.id, required this.name, required this.colors});
}

const List<AppThemePreset> appThemePresets = [
  AppThemePreset(id: 'default_black', name: 'Premium Midnight', colors: [Colors.black, Colors.grey]),
  AppThemePreset(id: 'blue_ocean', name: 'Deep Ocean', colors: [Color(0xFF007AFF), Color(0xFF00C6FF)]),
  AppThemePreset(id: 'sunset', name: 'Sunset Glow', colors: [Color(0xFFFF512F), Color(0xFFDD2476)]),
  AppThemePreset(id: 'cyberpunk', name: 'Cyberpunk Edge', colors: [Color(0xFF00F2FE), Color(0xFF4FACFE), Color(0xFFF093FB)]),
  AppThemePreset(id: 'forest', name: 'Lush Forest', colors: [Color(0xFF11998E), Color(0xFF38EF7D)]),
  AppThemePreset(id: 'lavender', name: 'Lavender Dream', colors: [Color(0xFFB224EF), Color(0xFF7579FF)]),
  AppThemePreset(id: 'ember', name: 'Ember Flame', colors: [Color(0xFFFF416C), Color(0xFFFF4B2B), Color(0xFFFF9068)]),
  AppThemePreset(id: 'neon_lime', name: 'Neon Lime', colors: [Color(0xFF00FF87), Color(0xFF60EFFF)]),
  AppThemePreset(id: 'custom_color', name: 'Custom Theme', colors: [Colors.transparent]), 
];

class LiveIndicatorPreset {
  final int colorValue; // 0 = Match Theme Default
  final String name;
  const LiveIndicatorPreset(this.colorValue, this.name);
}

const List<LiveIndicatorPreset> liveIndicatorPresets = [
  LiveIndicatorPreset(0, 'Match Theme'),
  LiveIndicatorPreset(0xFF22C55E, 'Classic Green'),
  LiveIndicatorPreset(0xFFB6F542, 'Neon Green'),
  LiveIndicatorPreset(0xFFEF4444, 'Live Red'),
  LiveIndicatorPreset(0xFF007AFF, 'Electric Blue'),
  LiveIndicatorPreset(0xFF00E5FF, 'Cyan Pulse'),
  LiveIndicatorPreset(0xFFFF9500, 'Amber Glow'),
  LiveIndicatorPreset(0xFFAF52DE, 'Violet'),
  LiveIndicatorPreset(0xFFFF2D55, 'Hot Pink'),
];

class WorkoutState extends ChangeNotifier {
  List<WorkoutDay> days = [];
  bool isDarkMode = true; 
  bool isKg = false; 
  bool isFirstLaunch = true; 
  
  String userName = "My Name";
  String? profileImagePath;

  bool _useMaterialYou = false; 
  bool get useMaterialYou => _useMaterialYou;

  String _themePresetId = 'default_black'; 
  String get themePresetId => _themePresetId;

  Color _customThemeColor = const Color(0xFF6200EE); 
  Color get customThemeColor => _customThemeColor;

  List<int> _customColorHistory = [];
  List<Color> get customColorHistory => _customColorHistory.map((v) => Color(v)).toList();

  Map<String, List<WeightRecord>> exerciseProgress = {};

  // THE FIX: Changed default toggles and widget order
  bool showCalendar = true;
  bool showTimer = true;
  bool showQuote = false; // Now turned off by default
  String customQuote = "Push harder than yesterday.";
  List<String> homeWidgetOrder = ['calendar', 'timer', 'quote']; // Quote is now at the bottom

  // ─── SESSION TRACKING ───
  List<WorkoutSession> sessionHistory = [];
  WorkoutSession? activeSession;

  // ─── BODY MEASUREMENTS ───
  List<MeasurementCategory> measurementCategories = [];
  Map<String, List<MeasurementRecord>> measurementHistory = {};
  int measurementReminderDays = 7;
  DateTime? lastMeasurementDate;
  int measurementRevision = 0;

  // ─── RUNNING TRACKER & BODY CALORIE PROFILE ───
  List<RunSession> runHistory = [];
  bool runUseMiles = false;
  bool runMapEnabled = false;
  bool runMapConsentAccepted = false;
  bool runLocationEnabled = false;
  String runMapProvider = 'osm_standard'; // 'osm_standard' | 'osm_hot' | 'opentopomap' | 'carto'
  String runCartoApiKey = '';
  String runMapColorId = 'auto'; // 'auto' | 'midnight' | 'ocean' | 'emerald' | 'crimson' | 'amber' | 'natural' | 'custom'
  int runMapCustomColorValue = 0xFF0A4DA2;
  double runTargetDistanceKm = 0.0;

  // Body metrics used for accurate GPS run calorie estimation
  double? profileWeightKg;
  double? profileHeightCm;
  int? profileAge;
  String profileSex = 'unspecified'; // 'male' | 'female' | 'unspecified'

  double get effectiveWeightKg {
    if (profileWeightKg != null && profileWeightKg! >= 25.0) {
      return profileWeightKg!;
    }
    for (final cat in measurementCategories) {
      final lower = cat.name.toLowerCase();
      if (lower.contains('weight') || lower == 'bw') {
        final hist = measurementHistory[cat.name];
        if (hist != null && hist.isNotEmpty) {
          final double val = hist.last.value;
          if (val > 20.0) {
            return cat.unit.toLowerCase() == 'lbs' ? val * 0.453592 : val;
          }
        }
      }
    }
    return 70.0;
  }

  double get effectiveHeightCm =>
      (profileHeightCm != null && profileHeightCm! >= 100.0) ? profileHeightCm! : 170.0;

  int get effectiveAge => (profileAge != null && profileAge! >= 10) ? profileAge! : 28;

  bool get hasCalorieProfile =>
      profileWeightKg != null && profileHeightCm != null;

  // ─── LIVE INDICATOR COLOR ───
  int _liveIndicatorColorValue = 0; // 0 = Match active theme color
  int get liveIndicatorColorValue => _liveIndicatorColorValue;

  String get liveIndicatorColorName {
    if (_liveIndicatorColorValue == 0) return 'Match Theme';
    for (final p in liveIndicatorPresets) {
      if (p.colorValue == _liveIndicatorColorValue) return p.name;
    }
    return 'Custom';
  }

  Color resolveLiveIndicatorColor(BuildContext context) {
    if (_liveIndicatorColorValue != 0) {
      return Color(_liveIndicatorColorValue);
    }
    final bool isPremiumBlack = !_useMaterialYou && _themePresetId == 'default_black';
    if (isPremiumBlack) {
      return isDarkMode ? Colors.white : Colors.black;
    }
    return Theme.of(context).colorScheme.primary;
  }

  void setLiveIndicatorColor(int colorValue) {
    _liveIndicatorColorValue = colorValue;
    _saveData();
  }

  WorkoutState() {
    loadData();
  }

  void completeFirstLaunch() {
    isFirstLaunch = false;
    _saveData();
  }

  void toggleTheme() {
    isDarkMode = !isDarkMode;
    _saveData();
  }

  void setDarkMode(bool value) {
    isDarkMode = value;
    _saveData();
  }

  void toggleWeightUnit() {
    isKg = !isKg;
    _saveData();
  }

  void updateUserName(String name) {
    userName = name;
    _saveData();
  }

  void updateProfileImage(String? path) {
    profileImagePath = path;
    _saveData();
  }

  void toggleMaterialYou() {
    _useMaterialYou = !_useMaterialYou;
    _saveData();
  }

  void setThemePreset(String id) {
    _themePresetId = id;
    if (_useMaterialYou) {
      _useMaterialYou = false; 
    }
    _saveData();
  }

  void setCustomThemeColor(Color color) {
    _customThemeColor = color;
    _themePresetId = 'custom_color';
    if (_useMaterialYou) _useMaterialYou = false;

    _customColorHistory.remove(color.toARGB32());
    _customColorHistory.insert(0, color.toARGB32());
    if (_customColorHistory.length > 8) {
      _customColorHistory.removeLast();
    }

    _saveData();
  }

  void toggleCalendar() {
    showCalendar = !showCalendar;
    _saveData();
  }

  void toggleTimer() {
    showTimer = !showTimer;
    _saveData();
  }

  void toggleQuote() {
    showQuote = !showQuote;
    _saveData();
  }

  void updateCustomQuote(String quote) {
    customQuote = quote;
    _saveData();
  }

  void reorderHomeWidgets(int oldIndex, int newIndex) {
    if (oldIndex < newIndex) newIndex -= 1;
    final item = homeWidgetOrder.removeAt(oldIndex);
    homeWidgetOrder.insert(newIndex, item);
    _saveData();
  }

  List<String> getUniqueExercises({String? dayId}) {
    Set<String> uniqueNames = {};
    var daysToScan = dayId == null ? days : days.where((d) => d.id == dayId);
    
    for (var day in daysToScan) {
      for (var workout in day.workouts) {
        if (!workout.isDivider && workout.name.trim().isNotEmpty) {
          String cleanName = workout.name.trim();
          cleanName = cleanName[0].toUpperCase() + cleanName.substring(1).toLowerCase();
          uniqueNames.add(cleanName);
        }
      }
    }
    List<String> sortedList = uniqueNames.toList();
    sortedList.sort();
    return sortedList;
  }

  double _calculateUniversal1RM(double weight, String unit, int reps) {
    double normKg = unit == 'lbs' ? weight / 2.20462 : weight;
    if (reps <= 1) return normKg;
    return normKg * (1 + (reps / 30.0)); 
  }

  bool addWeightRecord(String exerciseName, double weight, String unit, int reps) {
    bool isNewPR = false;
    double new1RM = _calculateUniversal1RM(weight, unit, reps);

    if (!exerciseProgress.containsKey(exerciseName) || exerciseProgress[exerciseName]!.isEmpty) {
      isNewPR = true;
      exerciseProgress[exerciseName] = [];
    } else {
      double currentMax1RM = exerciseProgress[exerciseName]!.map((r) => _calculateUniversal1RM(r.weight, r.unit, r.reps)).reduce(math.max);
      if (new1RM > currentMax1RM) isNewPR = true;
    }

    exerciseProgress[exerciseName]!.add(WeightRecord(date: DateTime.now(), weight: weight, unit: unit, reps: reps));
    _saveData();
    return isNewPR;
  }

  void deleteWeightRecord(String exerciseName, WeightRecord record) {
    if (exerciseProgress.containsKey(exerciseName)) {
      exerciseProgress[exerciseName]!.remove(record);
      if (exerciseProgress[exerciseName]!.isEmpty) {
        exerciseProgress.remove(exerciseName); 
      }
      _saveData();
    }
  }

  // ─── WEEKLY SCHEDULE ───
  
  void setScheduledDays(String dayId, List<int> weekdays) {
    var day = days.firstWhere((d) => d.id == dayId);
    day.scheduledDays = weekdays;
    _saveData();
  }

  /// Returns workout days scheduled for today (by weekday number)
  List<WorkoutDay> getTodaysWorkouts() {
    int today = DateTime.now().weekday; // 1=Mon, 7=Sun
    return days.where((d) => d.scheduledDays.contains(today)).toList();
  }

  /// Returns workout days scheduled for a specific weekday
  List<WorkoutDay> getWorkoutsForWeekday(int weekday) {
    return days.where((d) => d.scheduledDays.contains(weekday)).toList();
  }

  String getWeekdayShortName(int weekday) {
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return names[weekday - 1];
  }

  String getScheduleLabel(WorkoutDay day) {
    if (day.scheduledDays.isEmpty) return '';
    return day.scheduledDays.map((d) => getWeekdayShortName(d)).join(', ');
  }

  // ─── SESSION TRACKING ───
  
  void startSession(String dayId) {
    var day = days.firstWhere((d) => d.id == dayId);
    activeSession = WorkoutSession(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      dayId: dayId,
      dayName: day.name,
      startTime: DateTime.now(),
    );
    _saveData();
  }

  void endSession() {
    if (activeSession != null) {
      activeSession!.endTime = DateTime.now();
      sessionHistory.add(activeSession!);
      activeSession = null;
      _saveData();
    }
  }

  void cancelSession() {
    activeSession = null;
    _saveData();
  }

  void deleteSession(WorkoutSession session) {
    sessionHistory.removeWhere((s) => s.id == session.id);
    _saveData();
  }

  /// Average session duration in minutes
  double getAverageSessionDuration() {
    if (sessionHistory.isEmpty) return 0;
    var completedSessions = sessionHistory.where((s) => s.endTime != null).toList();
    if (completedSessions.isEmpty) return 0;
    double totalMinutes = completedSessions.fold(0.0, (sum, s) => sum + s.duration.inMinutes);
    return totalMinutes / completedSessions.length;
  }

  /// Number of sessions in the last 7 days
  int getWeeklySessionCount() {
    DateTime weekAgo = DateTime.now().subtract(const Duration(days: 7));
    return sessionHistory.where((s) => s.startTime.isAfter(weekAgo)).length;
  }

  /// Number of sessions this month
  int getMonthlySessionCount() {
    DateTime now = DateTime.now();
    return sessionHistory.where((s) => 
      s.startTime.year == now.year && s.startTime.month == now.month
    ).length;
  }

  /// Total sessions overall
  int get totalSessions => sessionHistory.length;

  // ─── BODY MEASUREMENTS ───

  static const List<String> allMeasurementUnits = ['cm', 'in', 'mm', 'kg', 'lbs', '%'];

  /// Returns the linear conversion multiplier when [fromUnit] and [toUnit] belong
  /// to the same physical dimension (length or mass); returns null otherwise.
  static double? measurementConversionFactor(String fromUnit, String toUnit) {
    final String from = fromUnit.trim().toLowerCase();
    final String to = toUnit.trim().toLowerCase();
    if (from == to) return 1.0;

    // Length factors relative to centimeters (cm = 1.0)
    const Map<String, double> lengthToCm = {
      'cm': 1.0,
      'mm': 0.1,
      'in': 2.54,
    };
    if (lengthToCm.containsKey(from) && lengthToCm.containsKey(to)) {
      return lengthToCm[from]! / lengthToCm[to]!;
    }

    // Mass factors relative to kilograms (kg = 1.0)
    const Map<String, double> massToKg = {
      'kg': 1.0,
      'lbs': 0.45359237,
    };
    if (massToKg.containsKey(from) && massToKg.containsKey(to)) {
      return massToKg[from]! / massToKg[to]!;
    }
    return null;
  }

  /// Formats a numeric measurement cleanly without long floating-point tails.
  static String formatMeasurementValue(double value) {
    final double rounded = (value * 10.0).round() / 10.0;
    if ((rounded - rounded.roundToDouble()).abs() < 0.001) {
      return rounded.round().toString();
    }
    return rounded.toStringAsFixed(1);
  }

  void addMeasurementCategory(String name, {String unit = 'cm'}) {
    if (!measurementCategories.any((c) => c.name.toLowerCase() == name.toLowerCase())) {
      measurementCategories.add(MeasurementCategory(name: name, unit: unit));
      measurementHistory[name] = [];
      measurementRevision++;
      _saveData();
    }
  }

  void updateMeasurementCategoryUnit(
    String categoryName,
    String newUnit, {
    bool convertValues = true,
  }) {
    final int idx = measurementCategories.indexWhere(
      (c) => c.name.toLowerCase() == categoryName.toLowerCase(),
    );
    if (idx < 0) return;
    final MeasurementCategory current = measurementCategories[idx];
    if (current.unit.toLowerCase() == newUnit.toLowerCase()) return;

    final double? factor = convertValues
        ? measurementConversionFactor(current.unit, newUnit)
        : null;

    measurementCategories[idx] = MeasurementCategory(name: current.name, unit: newUnit);
    if (factor != null) {
      final List<MeasurementRecord>? existing = measurementHistory[current.name];
      if (existing != null && existing.isNotEmpty) {
        measurementHistory[current.name] = existing.map((rec) {
          final double converted = (rec.value * factor * 100.0).round() / 100.0;
          return MeasurementRecord(date: rec.date, value: converted);
        }).toList();
      }
    }
    measurementRevision++;
    _saveData();
  }

  void deleteMeasurementCategory(String name) {
    measurementCategories.removeWhere((c) => c.name == name);
    measurementHistory.remove(name);
    measurementRevision++;
    _saveData();
  }

  void addMeasurementRecord(String categoryName, double value, {String? inputUnit}) {
    final int catIdx = measurementCategories.indexWhere(
      (c) => c.name.toLowerCase() == categoryName.toLowerCase(),
    );
    final String resolvedName = catIdx >= 0 ? measurementCategories[catIdx].name : categoryName;
    if (!measurementHistory.containsKey(resolvedName)) {
      measurementHistory[resolvedName] = [];
    }
    double storeValue = value;
    if (inputUnit != null && catIdx >= 0) {
      final String targetUnit = measurementCategories[catIdx].unit;
      final double? factor = measurementConversionFactor(inputUnit, targetUnit);
      if (factor != null && factor != 1.0) {
        storeValue = (value * factor * 100.0).round() / 100.0;
      }
    }
    measurementHistory[resolvedName]!.add(
      MeasurementRecord(date: DateTime.now(), value: storeValue),
    );
    lastMeasurementDate = DateTime.now();
    measurementRevision++;
    _saveData();
  }

  void deleteMeasurementRecord(String categoryName, MeasurementRecord record) {
    if (measurementHistory.containsKey(categoryName)) {
      measurementHistory[categoryName]!.remove(record);
      measurementRevision++;
      _saveData();
    }
  }

  void setMeasurementReminderDays(int days) {
    measurementReminderDays = days;
    measurementRevision++;
    _saveData();
  }

  bool get shouldRemindMeasurement {
    if (lastMeasurementDate == null) return measurementCategories.isNotEmpty;
    return DateTime.now().difference(lastMeasurementDate!).inDays >= measurementReminderDays;
  }

  // ─── RUNNING TRACKER ───

  void addRunSession(RunSession session) {
    if (runHistory.any((r) => r.id == session.id)) return;
    runHistory.add(session);
    _saveData();
  }

  void deleteRunSession(RunSession session) {
    runHistory.removeWhere((r) => r.id == session.id);
    _saveData();
  }

  void setRunUseMiles(bool value) {
    if (runUseMiles == value) return;
    runUseMiles = value;
    _saveData();
  }

  void setRunMapConsent(bool accepted, {bool enableMap = true}) {
    runMapConsentAccepted = accepted;
    runMapEnabled = accepted && enableMap;
    _saveData();
  }

  void setRunMapEnabled(bool enabled) {
    if (runMapEnabled == enabled) return;
    runMapEnabled = enabled;
    _saveData();
  }

  void setRunLocationEnabled(bool enabled) {
    if (runLocationEnabled == enabled) return;
    runLocationEnabled = enabled;
    _saveData();
  }

  void setRunMapProvider(String provider) {
    if (runMapProvider == provider) return;
    runMapProvider = provider;
    _saveData();
  }

  void setRunCartoApiKey(String apiKey) {
    final trimmed = apiKey.trim();
    if (runCartoApiKey == trimmed) return;
    runCartoApiKey = trimmed;
    _saveData();
  }

  void setRunMapColor(String colorId, {int? customColorValue}) {
    runMapColorId = colorId;
    if (customColorValue != null) {
      runMapCustomColorValue = customColorValue;
    }
    _saveData();
  }

  void setRunTargetDistanceKm(double distanceKm) {
    final clamped = distanceKm.clamp(0.0, 200.0);
    if ((runTargetDistanceKm - clamped).abs() < 0.001) return;
    runTargetDistanceKm = clamped;
    _saveData();
  }

  void setBodyProfile({
    double? weightKg,
    double? heightCm,
    int? age,
    String? sex,
  }) {
    if (weightKg != null) {
      profileWeightKg = weightKg > 0 ? weightKg.clamp(25.0, 250.0) : null;
    }
    if (heightCm != null) {
      profileHeightCm = heightCm > 0 ? heightCm.clamp(100.0, 250.0) : null;
    }
    if (age != null) {
      profileAge = age > 0 ? age.clamp(10, 100) : null;
    }
    if (sex != null) {
      profileSex = sex;
    }
    _saveData();
  }

  double getWeeklyRunDistanceMeters() {
    final weekAgo = DateTime.now().subtract(const Duration(days: 7));
    return runHistory
        .where((r) => r.startTime.isAfter(weekAgo))
        .fold(0.0, (sum, r) => sum + r.distanceMeters);
  }

  double getMonthlyRunDistanceMeters() {
    final now = DateTime.now();
    return runHistory
        .where((r) => r.startTime.year == now.year && r.startTime.month == now.month)
        .fold(0.0, (sum, r) => sum + r.distanceMeters);
  }

  double getTotalRunDistanceMeters() {
    return runHistory.fold(0.0, (sum, r) => sum + r.distanceMeters);
  }

  double getAverageRunPaceSecPerKm() {
    final gpsRuns = runHistory.where((r) => r.distanceKm >= 0.05 && r.durationSeconds > 0).toList();
    if (gpsRuns.isEmpty) return 0.0;
    final totalDistKm = gpsRuns.fold(0.0, (sum, r) => sum + r.distanceKm);
    final totalSec = gpsRuns.fold(0, (sum, r) => sum + r.durationSeconds);
    return totalDistKm > 0 ? totalSec / totalDistKm : 0.0;
  }

  // ─── EXPORT/IMPORT ───

  Future<void> exportData() async {
    try {
      Map<String, dynamic> backup = {
        'userName': userName,
        'isDarkMode': isDarkMode,
        'isKg': isKg, 
        'isFirstLaunch': isFirstLaunch,
        'useMaterialYou': _useMaterialYou,
        'themePresetId': _themePresetId, 
        'customThemeColor': _customThemeColor.toARGB32(),
        'customColorHistory': _customColorHistory,
        'liveIndicatorColorValue': _liveIndicatorColorValue,
        'exerciseProgress': exerciseProgress.map((k, v) => MapEntry(k, v.map((e) => e.toJson()).toList())), 
        'showCalendar': showCalendar,
        'showTimer': showTimer,
        'showQuote': showQuote,
        'customQuote': customQuote,
        'homeWidgetOrder': homeWidgetOrder,
        'sessionHistory': sessionHistory.map((s) => s.toJson()).toList(),
        'measurementCategories': measurementCategories.map((c) => c.toJson()).toList(),
        'measurementHistory': measurementHistory.map((k, v) => MapEntry(k, v.map((r) => r.toJson()).toList())),
        'measurementReminderDays': measurementReminderDays,
        'lastMeasurementDate': lastMeasurementDate?.toIso8601String(),
        'runHistory': runHistory.map((r) => r.toJson()).toList(),
        'runUseMiles': runUseMiles,
        'runMapConsentAccepted': runMapConsentAccepted,
        'runMapEnabled': runMapEnabled,
        'runMapProvider': runMapProvider,
        'runMapColorId': runMapColorId,
        'runMapCustomColorValue': runMapCustomColorValue,
        'runTargetDistanceKm': runTargetDistanceKm,
        if (profileWeightKg != null) 'profileWeightKg': profileWeightKg,
        if (profileHeightCm != null) 'profileHeightCm': profileHeightCm,
        if (profileAge != null) 'profileAge': profileAge,
        'profileSex': profileSex,
        if (runCartoApiKey.isNotEmpty) 'runCartoApiKey': runCartoApiKey,
      };

      if (profileImagePath != null && File(profileImagePath!).existsSync()) {
        backup['profileImageBase64'] = base64Encode(File(profileImagePath!).readAsBytesSync());
      }

      List<Map<String, dynamic>> daysBackup = [];
      for (var day in days) {
        var dayJson = day.toJson();
        if (day.imagePath != null && File(day.imagePath!).existsSync()) {
          dayJson['imageBase64'] = base64Encode(File(day.imagePath!).readAsBytesSync());
        }
        daysBackup.add(dayJson);
      }
      backup['days'] = daysBackup;

      String backupData = jsonEncode(backup);

      try {
        Uint8List fileBytes = Uint8List.fromList(utf8.encode(backupData));
        String? outputFile = await FilePicker.saveFile(
          dialogTitle: 'Save Workout Backup',
          fileName: 'WorkoutBackup.json',
          bytes: fileBytes, 
        );

        if (outputFile != null) {
          try {
            File file = File(outputFile);
            if (!file.existsSync() || file.lengthSync() == 0) {
              await file.writeAsString(backupData);
            }
          } catch (_) {}
        }
      } catch (e) {
        final directory = await getTemporaryDirectory();
        final file = File('${directory.path}/WorkoutBackup.json');
        await file.writeAsString(backupData);
        await SharePlus.instance.share(
          ShareParams(files: [XFile(file.path)], subject: 'My Workout Backup'),
        );
      }
    } catch (e) {
      debugPrint("Error exporting data: $e");
    }
  }

  Future<void> importData() async {
    try {
      FilePickerResult? result = await FilePicker.pickFiles(type: FileType.any);
      
      if (result != null && result.files.single.path != null) {
        File file = File(result.files.single.path!);
        String content = await file.readAsString();
        Map<String, dynamic> backup = jsonDecode(content);

        final dir = await getApplicationDocumentsDirectory();

        userName = backup['userName'] ?? "My Name";
        isDarkMode = backup['isDarkMode'] ?? true;
        isKg = backup['isKg'] ?? false; 
        isFirstLaunch = backup['isFirstLaunch'] ?? false;
        _useMaterialYou = backup['useMaterialYou'] ?? false;
        
        // THE FIX: Set fallback settings identically
        showCalendar = backup['showCalendar'] ?? true;
        showTimer = backup['showTimer'] ?? true;
        showQuote = backup['showQuote'] ?? false;
        customQuote = backup['customQuote'] ?? "Push harder than yesterday.";
        homeWidgetOrder = backup['homeWidgetOrder'] != null ? List<String>.from(backup['homeWidgetOrder']) : ['calendar', 'timer', 'quote'];

        if (backup['themePresetId'] != null && backup['themePresetId'] is String) {
          _themePresetId = backup['themePresetId'];
        } else {
          _themePresetId = 'default_black';
        }

        if (backup['customThemeColor'] != null) {
          _customThemeColor = Color(backup['customThemeColor']);
        }

        if (backup['customColorHistory'] != null) {
          _customColorHistory = List<int>.from(backup['customColorHistory']);
        }

        if (backup['liveIndicatorColorValue'] != null) {
          _liveIndicatorColorValue = backup['liveIndicatorColorValue'] as int;
        }

        if (backup['exerciseProgress'] != null) {
          Map<String, dynamic> epMap = backup['exerciseProgress'];
          exerciseProgress = epMap.map((k, v) => MapEntry(k, (v as List).map((e) => WeightRecord.fromJson(e)).toList()));
        }

        // Import session history
        if (backup['sessionHistory'] != null) {
          sessionHistory = (backup['sessionHistory'] as List).map((s) => WorkoutSession.fromJson(s)).toList();
        }

        // Import measurement categories and history
        if (backup['measurementCategories'] != null) {
          measurementCategories = (backup['measurementCategories'] as List).map((c) => MeasurementCategory.fromJson(c)).toList();
        }
        if (backup['measurementHistory'] != null) {
          Map<String, dynamic> mhMap = backup['measurementHistory'];
          measurementHistory = mhMap.map((k, v) => MapEntry(k, (v as List).map((r) => MeasurementRecord.fromJson(r)).toList()));
        }
        if (backup['measurementReminderDays'] != null) {
          measurementReminderDays = backup['measurementReminderDays'];
        }
        if (backup['lastMeasurementDate'] != null) {
          lastMeasurementDate = DateTime.parse(backup['lastMeasurementDate']);
        }
        measurementRevision++;

        // Import running history & settings
        if (backup['runHistory'] != null) {
          runHistory = (backup['runHistory'] as List)
              .map((r) => RunSession.fromJson(Map<String, dynamic>.from(r as Map)))
              .toList();
        }
        if (backup['runUseMiles'] != null) {
          runUseMiles = backup['runUseMiles'] as bool;
        }
        if (backup['runMapConsentAccepted'] != null) {
          runMapConsentAccepted = backup['runMapConsentAccepted'] as bool;
        }
        if (backup['runMapEnabled'] != null) {
          runMapEnabled = backup['runMapEnabled'] as bool;
        }
        if (backup['runMapProvider'] != null) {
          runMapProvider = backup['runMapProvider'].toString();
        }
        if (backup['runCartoApiKey'] != null) {
          runCartoApiKey = backup['runCartoApiKey'].toString();
        }
        if (backup['runMapColorId'] != null) {
          runMapColorId = backup['runMapColorId'].toString();
        }
        if (backup['runMapCustomColorValue'] != null) {
          runMapCustomColorValue = backup['runMapCustomColorValue'] as int;
        }
        if (backup['runTargetDistanceKm'] != null) {
          runTargetDistanceKm = (backup['runTargetDistanceKm'] as num).toDouble();
        }
        if (backup['profileWeightKg'] != null) {
          profileWeightKg = (backup['profileWeightKg'] as num).toDouble();
        }
        if (backup['profileHeightCm'] != null) {
          profileHeightCm = (backup['profileHeightCm'] as num).toDouble();
        }
        if (backup['profileAge'] != null) {
          profileAge = (backup['profileAge'] as num).toInt();
        }
        if (backup['profileSex'] != null) {
          profileSex = backup['profileSex'].toString();
        }

        if (backup['profileImageBase64'] != null) {
          File imgFile = File('${dir.path}/profile_${DateTime.now().millisecondsSinceEpoch}.jpg');
          await imgFile.writeAsBytes(base64Decode(backup['profileImageBase64']));
          profileImagePath = imgFile.path;
        }

        if (backup['days'] != null) {
          List<WorkoutDay> importedDays = [];
          for (var d in backup['days']) {
            if (d['imageBase64'] != null) {
              File imgFile = File('${dir.path}/day_${d['id']}_${DateTime.now().millisecondsSinceEpoch}.jpg');
              await imgFile.writeAsBytes(base64Decode(d['imageBase64']));
              d['imagePath'] = imgFile.path;
            }
            importedDays.add(WorkoutDay.fromJson(d));
          }
          days = importedDays;
        }

        _sortDays();
        await _saveData();
      }
    } catch (e) {
      debugPrint("Error importing data: $e");
    }
  }

  void addDay(String name) {
    days.add(WorkoutDay(id: DateTime.now().toString(), name: name, workouts: []));
    _sortDays();
    _saveData();
  }

  void renameDay(String dayId, String newName) {
    var day = days.firstWhere((d) => d.id == dayId);
    day.name = newName;
    _saveData();
  }

  void updateDayImage(String dayId, String? imagePath) {
    var day = days.firstWhere((d) => d.id == dayId);
    day.imagePath = imagePath;
    _saveData();
  }

  void togglePinDay(String dayId) {
    var day = days.firstWhere((d) => d.id == dayId);
    day.isPinned = !day.isPinned;
    _sortDays();
    _saveData();
  }

  void deleteDay(String dayId) {
    days.removeWhere((d) => d.id == dayId);
    _saveData();
  }

  void _sortDays() {
    List<WorkoutDay> pinned = days.where((d) => d.isPinned).toList();
    List<WorkoutDay> unpinned = days.where((d) => !d.isPinned).toList();
    days = [...pinned, ...unpinned];
  }

  void reorderDays(int oldIndex, int newIndex) {
    if (oldIndex < newIndex) newIndex -= 1;
    final item = days.removeAt(oldIndex);
    days.insert(newIndex, item);
    _saveData();
  }

  void addWorkout(String dayId, String name, {int sets = 3, int reps = 10, String? rpe}) {
    var day = days.firstWhere((d) => d.id == dayId);
    day.workouts.add(WorkoutItem(
      id: DateTime.now().toString(), 
      name: name, 
      sets: sets,
      reps: reps,
      rpe: rpe,
    ));
    _saveData();
  }

  void addDivider(String dayId) {
    var day = days.firstWhere((d) => d.id == dayId);
    day.workouts.add(WorkoutItem(id: DateTime.now().toString(), name: '', sets: 0, reps: 0, isDivider: true));
    _saveData();
  }

  void renameWorkout(String dayId, String workoutId, String newName, {int? newSets, int? newReps, String? newRpe}) {
    var day = days.firstWhere((d) => d.id == dayId);
    var workout = day.workouts.firstWhere((w) => w.id == workoutId);

    String oldNameClean = workout.name.trim();
    if (oldNameClean.isNotEmpty) {
      oldNameClean = oldNameClean[0].toUpperCase() + oldNameClean.substring(1).toLowerCase();
    }

    workout.name = newName;
    if (!workout.isDivider) {
      if (newSets != null) workout.sets = newSets;
      if (newReps != null) workout.reps = newReps;
      workout.rpe = newRpe;
    }

    String newNameClean = newName.trim();
    if (newNameClean.isNotEmpty) {
      newNameClean = newNameClean[0].toUpperCase() + newNameClean.substring(1).toLowerCase();
    }

    if (!workout.isDivider && oldNameClean != newNameClean && oldNameClean.isNotEmpty) {
      if (exerciseProgress.containsKey(oldNameClean)) {
        bool isStillUsed = false;
        for (var d in days) {
          for (var w in d.workouts) {
            if (!w.isDivider && w.id != workoutId) {
              String wName = w.name.trim();
              if (wName.isNotEmpty) {
                wName = wName[0].toUpperCase() + wName.substring(1).toLowerCase();
                if (wName == oldNameClean) {
                  isStillUsed = true;
                  break;
                }
              }
            }
          }
          if (isStillUsed) break;
        }

        if (!isStillUsed) {
          if (!exerciseProgress.containsKey(newNameClean)) {
            exerciseProgress[newNameClean] = [];
          }
          exerciseProgress[newNameClean]!.addAll(exerciseProgress[oldNameClean]!);
          exerciseProgress[newNameClean]!.sort((a, b) => a.date.compareTo(b.date));
          exerciseProgress.remove(oldNameClean);
        }
      }
    }
    _saveData();
  }

  void deleteWorkout(String dayId, String workoutId) {
    var day = days.firstWhere((d) => d.id == dayId);
    day.workouts.removeWhere((w) => w.id == workoutId);
    _saveData();
  }

  void toggleWorkoutCompletion(String dayId, String workoutId) {
    var day = days.firstWhere((d) => d.id == dayId);
    var workout = day.workouts.firstWhere((w) => w.id == workoutId);
    workout.isCompleted = !workout.isCompleted;
    _saveData();
  }

  void resetCompletedWorkouts(String dayId) {
    var day = days.firstWhere((d) => d.id == dayId);
    for (var w in day.workouts) {
      w.isCompleted = false;
    }
    _saveData();
  }

  bool hasCompletedWorkouts(String dayId) {
    var day = days.firstWhere((d) => d.id == dayId, orElse: () => WorkoutDay(id: '', name: '', workouts: []));
    return day.workouts.any((w) => w.isCompleted && !w.isDivider);
  }

  void reorderWorkouts(String dayId, int oldIndex, int newIndex) {
    var day = days.firstWhere((d) => d.id == dayId);
    if (oldIndex < newIndex) newIndex -= 1;
    final item = day.workouts.removeAt(oldIndex);
    day.workouts.insert(newIndex, item);
    _saveData();
  }

  Future<void> _saveData() async {
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    
    await prefs.setBool('is_first_launch', isFirstLaunch);
    await prefs.setBool('is_dark_mode', isDarkMode);
    await prefs.setBool('is_kg', isKg); 
    await prefs.setString('user_name', userName);
    await prefs.setBool('use_material_you', _useMaterialYou);
    await prefs.setString('theme_preset', _themePresetId);
    await prefs.setInt('custom_theme_color', _customThemeColor.toARGB32());
    await prefs.setString('custom_color_history', jsonEncode(_customColorHistory)); 
    await prefs.setInt('live_indicator_color', _liveIndicatorColorValue);
    
    await prefs.setBool('show_calendar', showCalendar);
    await prefs.setBool('show_timer', showTimer);
    await prefs.setBool('show_quote', showQuote);
    await prefs.setString('custom_quote', customQuote);
    await prefs.setStringList('home_widget_order', homeWidgetOrder);

    if (profileImagePath != null) {
      await prefs.setString('profile_image', profileImagePath!);
    } else {
      await prefs.remove('profile_image');
    }
    
    List<String> jsonList = days.map((d) => jsonEncode(d.toJson())).toList();
    await prefs.setStringList('workout_days', jsonList);

    await prefs.setString('exercise_progress', jsonEncode(exerciseProgress.map((k, v) => MapEntry(k, v.map((e) => e.toJson()).toList()))));

    // Save session tracking
    await prefs.setString('session_history', jsonEncode(sessionHistory.map((s) => s.toJson()).toList()));
    if (activeSession != null) {
      await prefs.setString('active_session', jsonEncode(activeSession!.toJson()));
    } else {
      await prefs.remove('active_session');
    }

    // Save body measurements
    await prefs.setString('measurement_categories', jsonEncode(measurementCategories.map((c) => c.toJson()).toList()));
    await prefs.setString('measurement_history', jsonEncode(measurementHistory.map((k, v) => MapEntry(k, v.map((r) => r.toJson()).toList()))));
    await prefs.setInt('measurement_reminder_days', measurementReminderDays);
    if (lastMeasurementDate != null) {
      await prefs.setString('last_measurement_date', lastMeasurementDate!.toIso8601String());
    }

    // Save running tracker history & preferences
    await prefs.setString('run_history', jsonEncode(runHistory.map((r) => r.toJson()).toList()));
    await prefs.setBool('run_use_miles', runUseMiles);
    await prefs.setBool('run_map_enabled', runMapEnabled);
    await prefs.setBool('run_map_consent', runMapConsentAccepted);
    await prefs.setBool('run_location_enabled', runLocationEnabled);
    await prefs.setString('run_map_provider', runMapProvider);
    await prefs.setString('run_carto_api_key', runCartoApiKey);
    await prefs.setString('run_map_color_id', runMapColorId);
    await prefs.setInt('run_map_custom_color', runMapCustomColorValue);
    await prefs.setDouble('run_target_distance_km', runTargetDistanceKm);

    if (profileWeightKg != null) {
      await prefs.setDouble('profile_weight_kg', profileWeightKg!);
    } else {
      await prefs.remove('profile_weight_kg');
    }
    if (profileHeightCm != null) {
      await prefs.setDouble('profile_height_cm', profileHeightCm!);
    } else {
      await prefs.remove('profile_height_cm');
    }
    if (profileAge != null) {
      await prefs.setInt('profile_age', profileAge!);
    } else {
      await prefs.remove('profile_age');
    }
    await prefs.setString('profile_sex', profileSex);

    // Update Android home screen widgets with latest data
    HomeWidgetService.updateAllWidgets(this);
  }

  Future<void> loadData() async {
    final prefs = await SharedPreferences.getInstance();
    
    isFirstLaunch = prefs.getBool('is_first_launch') ?? true; 
    isDarkMode = prefs.getBool('is_dark_mode') ?? true;
    isKg = prefs.getBool('is_kg') ?? false; 
    userName = prefs.getString('user_name') ?? "My Name";
    profileImagePath = prefs.getString('profile_image');
    
    _useMaterialYou = prefs.getBool('use_material_you') ?? false;
    _themePresetId = prefs.getString('theme_preset') ?? 'default_black';
    
    showCalendar = prefs.getBool('show_calendar') ?? true;
    showTimer = prefs.getBool('show_timer') ?? true;
    showQuote = prefs.getBool('show_quote') ?? false; // THE FIX: Default Off
    customQuote = prefs.getString('custom_quote') ?? "Push harder than yesterday.";
    homeWidgetOrder = prefs.getStringList('home_widget_order') ?? ['calendar', 'timer', 'quote']; // THE FIX: Order

    int? customColorVal = prefs.getInt('custom_theme_color');
    _customThemeColor = customColorVal != null ? Color(customColorVal) : const Color(0xFF6200EE);

    String? historyJson = prefs.getString('custom_color_history');
    if (historyJson != null) {
      _customColorHistory = List<int>.from(jsonDecode(historyJson));
    }
    _liveIndicatorColorValue = prefs.getInt('live_indicator_color') ?? 0;

    List<String>? jsonList = prefs.getStringList('workout_days');
    if (jsonList != null && jsonList.isNotEmpty) {
      days = jsonList.map((j) => WorkoutDay.fromJson(jsonDecode(j))).toList();
      _sortDays(); 
    } else {
      days = []; 
    }

    String? progressJson = prefs.getString('exercise_progress');
    if (progressJson != null) {
      Map<String, dynamic> decoded = jsonDecode(progressJson);
      exerciseProgress = decoded.map((k, v) => MapEntry(k, (v as List).map((e) => WeightRecord.fromJson(e)).toList()));
    }

    // Load session tracking
    String? sessionJson = prefs.getString('session_history');
    if (sessionJson != null) {
      List<dynamic> decoded = jsonDecode(sessionJson);
      sessionHistory = decoded.map((s) => WorkoutSession.fromJson(s)).toList();
    }
    String? activeJson = prefs.getString('active_session');
    if (activeJson != null) {
      activeSession = WorkoutSession.fromJson(jsonDecode(activeJson));
    }

    // Load body measurements
    String? catJson = prefs.getString('measurement_categories');
    if (catJson != null) {
      List<dynamic> decoded = jsonDecode(catJson);
      measurementCategories = decoded.map((c) => MeasurementCategory.fromJson(c)).toList();
    }
    String? mhJson = prefs.getString('measurement_history');
    if (mhJson != null) {
      Map<String, dynamic> decoded = jsonDecode(mhJson);
      measurementHistory = decoded.map((k, v) => MapEntry(k, (v as List).map((r) => MeasurementRecord.fromJson(r)).toList()));
    }
    measurementReminderDays = prefs.getInt('measurement_reminder_days') ?? 7;
    String? lastMeasDate = prefs.getString('last_measurement_date');
    if (lastMeasDate != null) {
      lastMeasurementDate = DateTime.parse(lastMeasDate);
    }
    measurementRevision++;

    // Load running tracker history & preferences
    String? runJson = prefs.getString('run_history');
    if (runJson != null) {
      List<dynamic> decoded = jsonDecode(runJson);
      runHistory = decoded
          .map((r) => RunSession.fromJson(Map<String, dynamic>.from(r as Map)))
          .toList();
    }
    runUseMiles = prefs.getBool('run_use_miles') ?? false;
    runMapEnabled = prefs.getBool('run_map_enabled') ?? false;
    runMapConsentAccepted = prefs.getBool('run_map_consent') ?? false;
    runLocationEnabled = prefs.getBool('run_location_enabled') ?? false;
    runMapProvider = prefs.getString('run_map_provider') ?? 'osm_standard';
    runCartoApiKey = prefs.getString('run_carto_api_key') ?? '';
    runMapColorId = prefs.getString('run_map_color_id') ?? 'auto';
    runMapCustomColorValue = prefs.getInt('run_map_custom_color') ?? 0xFF0A4DA2;
    runTargetDistanceKm = prefs.getDouble('run_target_distance_km') ?? 0.0;
    profileWeightKg = prefs.getDouble('profile_weight_kg');
    profileHeightCm = prefs.getDouble('profile_height_cm');
    profileAge = prefs.getInt('profile_age');
    profileSex = prefs.getString('profile_sex') ?? 'unspecified';

    notifyListeners();

    // Sync data to Android home screen widgets on load
    HomeWidgetService.updateAllWidgets(this);
  }
}
