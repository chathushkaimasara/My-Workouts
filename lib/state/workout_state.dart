import 'dart:async';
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
import '../data/app_icon_service.dart';
import '../data/google_drive_service.dart';
import '../data/health_sync_service.dart';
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

  String appIconId = 'dark';

  bool frostedBlurEnabled = false;
  double blurIntensity = 0.55;

  Color _customThemeColor = const Color(0xFF6200EE); 
  Color get customThemeColor => _customThemeColor;

  List<int> _customColorHistory = [];
  List<Color> get customColorHistory => _customColorHistory.map((v) => Color(v)).toList();

  Map<String, List<WeightRecord>> exerciseProgress = {};

  // THE FIX: Changed default toggles and widget order
  bool showTodaysWorkout = true;
  bool showCalendar = true;
  bool showTimer = true;
  bool showQuote = false; // Now turned off by default
  String customQuote = "Push harder than yesterday.";
  List<String> homeWidgetOrder = ['calendar', 'timer', 'quote']; // Quote is now at the bottom

  // ─── SESSION TRACKING ───
  List<WorkoutSession> sessionHistory = [];
  WorkoutSession? activeSession;

  // ─── GYM ATTENDANCE DAYS TRACKING ───
  Set<String> gymDays = <String>{};
  int gymDayColorValue = 0;

  static const List<LiveIndicatorPreset> gymDayColorPresets = [
    LiveIndicatorPreset(0, 'Match Theme'),
    LiveIndicatorPreset(0xFFEF4444, 'Crimson'),
    LiveIndicatorPreset(0xFFE8F54F, 'Electric Lime'),
    LiveIndicatorPreset(0xFF22C55E, 'Emerald'),
    LiveIndicatorPreset(0xFF3B82F6, 'Ocean Blue'),
    LiveIndicatorPreset(0xFFF97316, 'Flame'),
    LiveIndicatorPreset(0xFFA855F7, 'Violet'),
    LiveIndicatorPreset(0xFFEC4899, 'Hot Pink'),
  ];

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

  // ─── GOOGLE HEALTH CONNECT SYNC ───
  bool healthConnectEnabled = false;
  bool autoSyncRunsToHealth = false;
  DateTime? lastHealthSyncTime;
  TodayHealthOverview? todayHealthOverview;
  bool isSyncingHealth = false;
  String healthSyncStatus = '';
  Set<String> _exportedRunIds = <String>{};
  Timer? _autoHealthSyncTimer;

  // ─── GOOGLE ACCOUNT & GOOGLE DRIVE BACKUP ───
  String? googleAccountName;
  String? googleAccountEmail;
  String? googleAccountPhotoUrl;
  String? googleLocalAvatarPath;
  String googleCustomWebClientId = '';
  DateTime? lastDriveBackupTime;
  bool isBackingUpToDrive = false;
  String googleDriveStatus = '';

  bool get isGoogleSignedIn =>
      googleAccountEmail != null && googleAccountEmail!.trim().isNotEmpty;

  /// Shows the user's explicit app name when customized, otherwise Gmail account name.
  String get effectiveDisplayName {
    final trimmed = userName.trim();
    if (trimmed.isNotEmpty && trimmed != 'My Name') {
      return userName;
    }
    if (googleAccountName != null && googleAccountName!.trim().isNotEmpty) {
      return googleAccountName!.trim();
    }
    return trimmed.isNotEmpty ? userName : 'My Name';
  }

  /// Shows the user's local custom avatar when set, otherwise falls back to downloaded Gmail avatar.
  String? get effectiveProfileImagePath {
    if (profileImagePath != null &&
        profileImagePath!.trim().isNotEmpty &&
        File(profileImagePath!).existsSync()) {
      return profileImagePath;
    }
    if (googleLocalAvatarPath != null &&
        googleLocalAvatarPath!.trim().isNotEmpty &&
        File(googleLocalAvatarPath!).existsSync()) {
      return googleLocalAvatarPath;
    }
    return null;
  }

  int get totalWorkoutCaloriesBurned => sessionHistory.fold<int>(
        0,
        (sum, s) => sum + (s.healthData?.displayCalories ?? 0),
      );

  int get totalRunCaloriesBurned => runHistory.fold<int>(
        0,
        (sum, r) => sum + (r.healthData?.displayCalories ?? r.calories),
      );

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

  Future<void>? _activeLoadFuture;
  SharedPreferences? _prefs;
  Future<void>? _activeSaveFuture;
  bool _saveRequestedAgain = false;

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

  void toggleFrostedBlur() {
    frostedBlurEnabled = !frostedBlurEnabled;
    _saveData();
  }

  void setBlurIntensity(double value) {
    final double clamped = value.clamp(0.15, 1.0);
    if ((blurIntensity - clamped).abs() < 0.005) return;
    blurIntensity = clamped;
    _saveData();
  }

  Future<void> setAppIcon(String iconId) async {
    final normalized = AppIconService.normalizeIconId(iconId);
    appIconId = normalized;
    notifyListeners();
    final prefs = _prefs ??= await SharedPreferences.getInstance();
    await prefs.setString('app_icon_id', normalized);
    await AppIconService.setAppIcon(normalized);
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

  void toggleTodaysWorkout() {
    showTodaysWorkout = !showTodaysWorkout;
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
      final finished = activeSession!;
      sessionHistory.add(finished);
      activeSession = null;
      _saveData();
      _scheduleAutoHealthSync();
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

  // ─── GYM ATTENDANCE DAYS TRACKING ───

  static String formatGymDateKey(DateTime date) {
    final String y = date.year.toString().padLeft(4, '0');
    final String m = date.month.toString().padLeft(2, '0');
    final String d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static DateTime? parseGymDateKey(String key) {
    final parts = key.trim().split('-');
    if (parts.length != 3) return null;
    final int? y = int.tryParse(parts[0]);
    final int? m = int.tryParse(parts[1]);
    final int? d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    if (y < 2000 || y > 2100 || m < 1 || m > 12 || d < 1 || d > 31) return null;
    final DateTime dt = DateTime(y, m, d);
    if (dt.year != y || dt.month != m || dt.day != d) return null;
    return dt;
  }

  bool isGymDay(DateTime date) => gymDays.contains(formatGymDateKey(date));

  bool get isTodayGymMarked => isGymDay(DateTime.now());

  bool toggleTodayGymDay() => toggleGymDay(DateTime.now());

  bool toggleGymDay(DateTime date) {
    final String key = formatGymDateKey(date);
    final bool nextState;
    if (gymDays.contains(key)) {
      gymDays.remove(key);
      nextState = false;
    } else {
      gymDays.add(key);
      nextState = true;
    }
    _saveData();
    notifyListeners();
    return nextState;
  }

  void setGymDay(DateTime date, bool marked) {
    final String key = formatGymDateKey(date);
    final bool changed = marked ? gymDays.add(key) : gymDays.remove(key);
    if (!changed) return;
    _saveData();
    notifyListeners();
  }

  int gymDayCountForYear(int year) {
    final String prefix = '${year.toString().padLeft(4, '0')}-';
    int count = 0;
    for (final String k in gymDays) {
      if (k.startsWith(prefix)) count++;
    }
    return count;
  }

  int gymDayCountForMonth(int year, int month) {
    final String prefix =
        '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-';
    int count = 0;
    for (final String k in gymDays) {
      if (k.startsWith(prefix)) count++;
    }
    return count;
  }

  List<int> get availableGymYears {
    final Set<int> years = <int>{DateTime.now().year};
    for (final String k in gymDays) {
      final int? y = int.tryParse(k.split('-').first);
      if (y != null && y >= 2000 && y <= 2100) years.add(y);
    }
    final list = years.toList()..sort();
    return list;
  }

  void setGymDayColor(int argb) {
    if (gymDayColorValue == argb) return;
    gymDayColorValue = argb;
    _saveData();
    notifyListeners();
  }

  Color resolveGymDayColor(BuildContext context) {
    if (gymDayColorValue == 0) {
      if (!_useMaterialYou && _themePresetId == 'default_black') {
        return isDarkMode ? Colors.white : Colors.black;
      }
      return Theme.of(context).colorScheme.primary;
    }
    return Color(gymDayColorValue);
  }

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
    if (healthConnectEnabled &&
        autoSyncRunsToHealth &&
        !session.id.startsWith('hc_run_')) {
      unawaited(_pushSingleRunToHealthConnect(session));
    }
    _scheduleAutoHealthSync();
  }

  Future<void> _pushSingleRunToHealthConnect(RunSession run) async {
    if (_exportedRunIds.contains(run.id)) return;
    final ok = await HealthSyncService.instance.writeRunSessionToHealthConnect(run);
    if (ok) {
      _exportedRunIds.add(run.id);
      await _saveData();
    }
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

  // ─── GOOGLE HEALTH CONNECT SYNC ───

  void _scheduleAutoHealthSync() {
    if (!healthConnectEnabled) return;
    _autoHealthSyncTimer?.cancel();
    _autoHealthSyncTimer = Timer(const Duration(seconds: 2), () {
      syncHealthData(silentOnly: true, importWatchRuns: true);
    });
  }

  void setHealthConnectEnabled(bool enabled) {
    if (healthConnectEnabled == enabled) return;
    healthConnectEnabled = enabled;
    if (!enabled) {
      _autoHealthSyncTimer?.cancel();
    } else {
      healthSyncStatus = '';
    }
    _saveData();
  }

  Future<void> setAutoSyncRunsToHealth(bool enabled) async {
    if (enabled) {
      final bool granted =
          await HealthSyncService.instance.requestRunningWritePermissions();
      if (!granted) {
        healthSyncStatus =
            'Grant Health Connect write permissions to export runs';
        notifyListeners();
        return;
      }
    }
    autoSyncRunsToHealth = enabled;
    await _saveData();
  }

  Future<HealthIntegrationAvailability> checkGoogleHealthAvailability() =>
      HealthSyncService.instance.checkAvailability();

  Future<bool> hasGoogleHealthPermissions() =>
      HealthSyncService.instance.hasPermissions();

  /// Verifies real OS availability + live OS Health Connect permissions so UI state stays 100% accurate.
  Future<bool> verifyGoogleHealthConnectivity() async {
    final avail = await HealthSyncService.instance.checkAvailability();
    if (avail != HealthIntegrationAvailability.available) {
      if (healthConnectEnabled) {
        healthConnectEnabled = false;
        await _saveData();
      }
      return false;
    }
    final bool hasPerm = await HealthSyncService.instance.hasPermissions();
    if (!hasPerm && healthConnectEnabled) {
      healthConnectEnabled = false;
      healthSyncStatus = 'Permissions revoked in Health Connect settings';
      await _saveData();
    }
    return hasPerm && healthConnectEnabled;
  }

  Future<bool> connectGoogleHealth({bool requestRunWrite = false}) async {
    final availability = await HealthSyncService.instance.checkAvailability();
    if (availability == HealthIntegrationAvailability.needsHealthConnectInstall) {
      healthSyncStatus = 'Install Google Health Connect from Play Store';
      notifyListeners();
      await HealthSyncService.instance.installHealthConnect();
      return false;
    }
    if (availability != HealthIntegrationAvailability.available) {
      healthSyncStatus = 'Google Health Connect is unavailable on this device';
      notifyListeners();
      return false;
    }

    final bool granted = await HealthSyncService.instance.requestPermissions();
    if (granted) {
      if (requestRunWrite) {
        await HealthSyncService.instance.requestRunningWritePermissions();
      }
      healthConnectEnabled = true;
      healthSyncStatus = 'Connected to Google Health Connect';
      await _saveData();
      await syncHealthData(silentOnly: true, importWatchRuns: true);
      return true;
    } else {
      healthConnectEnabled = false;
      healthSyncStatus = 'Health permissions not granted';
      await _saveData();
      return false;
    }
  }

  Future<void> disconnectGoogleHealth({bool revokePermissions = false}) async {
    _autoHealthSyncTimer?.cancel();
    healthConnectEnabled = false;
    todayHealthOverview = null;
    healthSyncStatus = revokePermissions
        ? 'Permissions revoked & disconnected'
        : 'Disconnected from Google Health';
    if (revokePermissions) {
      await HealthSyncService.instance.revokePermissions();
    }
    await _saveData();
  }

  /// Signs out active Google session + revokes Health Connect permissions and opens
  /// system Health Connect settings so user can switch Google account cleanly.
  Future<bool> signOutAndSwitchHealthAccount({
    bool openSystemHealthSettings = true,
  }) async {
    _autoHealthSyncTimer?.cancel();
    healthConnectEnabled = false;
    autoSyncRunsToHealth = false;
    todayHealthOverview = null;
    lastHealthSyncTime = null;
    await HealthSyncService.instance.revokePermissions();
    await signOutGoogleAccount(revokeAccess: true);
    healthSyncStatus =
        'Signed out — switch Google account in Health Connect and tap Reconnect';
    await _saveData();
    if (openSystemHealthSettings) {
      await HealthSyncService.instance.openHealthConnectSettings();
    }
    return true;
  }

  Future<bool> openHealthConnectSystemSettings() =>
      HealthSyncService.instance.openHealthConnectSettings();

  /// Fetch recent Google Health Connect records and map Heart Rate, Calories,
  /// Active Minutes, Steps, Distance, and Device Source onto logged sessions & runs.
  Future<HealthSyncBatchResult> syncHealthData({
    bool importUnmatchedWorkouts = false,
    bool importWatchRuns = true,
    bool syncBodyMetrics = true,
    bool silentOnly = false,
  }) async {
    if (isSyncingHealth) {
      return const HealthSyncBatchResult(
        authorized: false,
        message: 'Sync already in progress',
      );
    }

    isSyncingHealth = true;
    if (!silentOnly) {
      healthSyncStatus = 'Syncing with Google Health...';
    }
    notifyListeners();

    try {
      final avail = await HealthSyncService.instance.checkAvailability();
      if (avail != HealthIntegrationAvailability.available) {
        healthConnectEnabled = false;
        healthSyncStatus = 'Google Health Connect is unavailable';
        await _saveData();
        return HealthSyncBatchResult(
          authorized: false,
          message: healthSyncStatus,
        );
      }

      final bool granted = silentOnly
          ? await HealthSyncService.instance.hasPermissions()
          : await HealthSyncService.instance.requestPermissions();

      if (!granted) {
        healthConnectEnabled = false;
        healthSyncStatus = 'Health permissions required to sync watch data';
        await _saveData();
        return HealthSyncBatchResult(
          authorized: false,
          message: healthSyncStatus,
        );
      }

      if (!healthConnectEnabled) {
        healthConnectEnabled = true;
      }

      // Optionally push any unsynced app runs to Google Health Connect
      int exportedRuns = 0;
      if (autoSyncRunsToHealth) {
        final bool canWrite =
            await HealthSyncService.instance.hasRunningWritePermissions();
        if (canWrite) {
          for (final run in runHistory) {
            if (run.id.startsWith('hc_run_') || _exportedRunIds.contains(run.id)) {
              continue;
            }
            if (run.durationSeconds < 20) continue;
            final ok =
                await HealthSyncService.instance.writeRunSessionToHealthConnect(run);
            if (ok) {
              _exportedRunIds.add(run.id);
              exportedRuns++;
            }
          }
        }
      }

      final DateTime now = DateTime.now();
      DateTime earliestNeeded = now.subtract(const Duration(days: 14));
      final DateTime oldestAllowed = now.subtract(const Duration(days: 30));

      for (final s in sessionHistory) {
        if (s.endTime != null &&
            s.healthData == null &&
            s.startTime.isAfter(oldestAllowed) &&
            s.startTime.isBefore(earliestNeeded)) {
          earliestNeeded = s.startTime.subtract(const Duration(minutes: 10));
        }
      }
      for (final r in runHistory) {
        if (r.healthData == null &&
            r.startTime.isAfter(oldestAllowed) &&
            r.startTime.isBefore(earliestNeeded)) {
          earliestNeeded = r.startTime.subtract(const Duration(minutes: 10));
        }
      }

      final List<HealthSyncSample> samples =
          await HealthSyncService.instance.fetchSamples(
        start: earliestNeeded,
        end: now,
      );

      final result = applyHealthSamplesToHistory(
        samples,
        importUnmatchedWorkouts: importUnmatchedWorkouts,
        importWatchRuns: importWatchRuns,
        syncBodyMetrics: syncBodyMetrics,
        exportedRunsCount: exportedRuns,
        referenceNow: now,
      );
      return result;
    } catch (e) {
      healthSyncStatus = 'Health sync error: $e';
      notifyListeners();
      return HealthSyncBatchResult(authorized: false, message: healthSyncStatus);
    } finally {
      isSyncingHealth = false;
      notifyListeners();
    }
  }

  /// Sync Health Connect telemetry for a single specific logged [WorkoutSession].
  Future<HealthSessionMetrics?> syncSingleWorkoutSession(
    WorkoutSession session,
  ) async {
    final DateTime end = session.endTime ?? DateTime.now();
    final bool granted = await HealthSyncService.instance.requestPermissions();
    if (!granted) {
      healthSyncStatus = 'Health permissions required';
      notifyListeners();
      return null;
    }
    isSyncingHealth = true;
    notifyListeners();
    try {
      final List<HealthSyncSample> samples =
          await HealthSyncService.instance.fetchSamples(
        start: session.startTime.subtract(const Duration(minutes: 10)),
        end: end.add(const Duration(minutes: 10)),
      );
      final HealthSessionMetrics metrics =
          HealthSyncService.aggregateSessionMetrics(
        samples: samples,
        windowStart: session.startTime,
        windowEnd: end,
      );
      if (metrics.hasMetrics) {
        session.healthData = metrics;
        lastHealthSyncTime = DateTime.now();
        healthSyncStatus = 'Synced ${session.dayName}';
        await _saveData();
        return metrics;
      }
      healthSyncStatus = 'No smartwatch metrics recorded in this time window';
      return null;
    } finally {
      isSyncingHealth = false;
      notifyListeners();
    }
  }

  /// Pure-Dart mapper that enriches [sessionHistory], [runHistory], imports
  /// watch-recorded runs/workouts, and updates optional body metrics from [samples].
  HealthSyncBatchResult applyHealthSamplesToHistory(
    List<HealthSyncSample> samples, {
    bool importUnmatchedWorkouts = false,
    bool importWatchRuns = true,
    bool syncBodyMetrics = true,
    int exportedRunsCount = 0,
    DateTime? referenceNow,
  }) {
    final DateTime now = referenceNow ?? DateTime.now();
    final TodayHealthOverview overview = HealthSyncService.buildTodayOverview(
      samples,
      referenceNow: now,
    );
    todayHealthOverview = overview;

    int updatedSessions = 0;
    final List<HealthTimeWindow> mappedSessionWindows = <HealthTimeWindow>[];

    for (final session in sessionHistory) {
      final DateTime winEnd = session.endTime ?? now;
      mappedSessionWindows
          .add(HealthTimeWindow(start: session.startTime, end: winEnd));
      if (session.endTime == null) continue;
      if (now.difference(session.startTime).inDays > 30) continue;

      final HealthSessionMetrics metrics =
          HealthSyncService.aggregateSessionMetrics(
        samples: samples,
        windowStart: session.startTime,
        windowEnd: winEnd,
      );
      if (metrics.hasMetrics) {
        session.healthData = metrics;
        updatedSessions++;
      }
    }

    int updatedRuns = 0;
    final List<HealthTimeWindow> mappedRunWindows = <HealthTimeWindow>[];
    for (int i = 0; i < runHistory.length; i++) {
      final RunSession run = runHistory[i];
      mappedRunWindows
          .add(HealthTimeWindow(start: run.startTime, end: run.endTime));
      if (now.difference(run.startTime).inDays > 30) continue;

      final HealthSessionMetrics metrics =
          HealthSyncService.aggregateSessionMetrics(
        samples: samples,
        windowStart: run.startTime,
        windowEnd: run.endTime,
      );
      if (metrics.hasMetrics) {
        runHistory[i] = run.copyWithHealthData(metrics);
        updatedRuns++;
      }
    }

    // Import watch-tracked Running / Walking workouts cleanly into Run History
    final List<RunSession> unmatchedRuns =
        HealthSyncService.extractUnmatchedWatchRuns(
      samples: samples,
      existingRunWindows: mappedRunWindows,
    );
    int importedRunsCount = 0;
    if (importWatchRuns && unmatchedRuns.isNotEmpty) {
      for (final r in unmatchedRuns) {
        if (runHistory.any((existing) => existing.id == r.id)) continue;
        runHistory.add(r);
        importedRunsCount++;
      }
      if (importedRunsCount > 0) {
        runHistory.sort((a, b) => b.startTime.compareTo(a.startTime));
      }
    }

    final List<WatchWorkoutCandidate> unmatched =
        HealthSyncService.extractUnmatchedWatchWorkouts(
      samples: samples,
      existingSessionWindows: [...mappedSessionWindows, ...mappedRunWindows],
    );

    int importedCount = 0;
    if (importUnmatchedWorkouts && unmatched.isNotEmpty) {
      for (final cand in unmatched) {
        if (sessionHistory.any((s) => s.id == cand.id)) continue;
        sessionHistory.add(
          WorkoutSession(
            id: cand.id,
            dayId: 'health_connect',
            dayName: cand.activityTitle,
            startTime: cand.startTime,
            endTime: cand.endTime,
            healthData: cand.metrics,
          ),
        );
        importedCount++;
      }
      if (importedCount > 0) {
        sessionHistory.sort((a, b) => a.startTime.compareTo(b.startTime));
      }
    }

    if (syncBodyMetrics) {
      if (overview.latestWeightKg != null) {
        profileWeightKg = overview.latestWeightKg!.clamp(25.0, 250.0);
      }
      if (overview.latestHeightCm != null) {
        profileHeightCm = overview.latestHeightCm!.clamp(100.0, 250.0);
      }
    }

    lastHealthSyncTime = now;
    final int totalChanged =
        updatedSessions + updatedRuns + importedCount + importedRunsCount + exportedRunsCount;
    healthSyncStatus = totalChanged > 0
        ? 'Synced $updatedSessions workout(s) • ${updatedRuns + importedRunsCount} run(s)'
            '${exportedRunsCount > 0 ? " • Exported $exportedRunsCount" : ""}'
        : (samples.isEmpty
            ? 'Connected • No wearable records found in last 14 days'
            : 'Up to date • Today: ${overview.todaySteps} steps');

    _saveData();

    return HealthSyncBatchResult(
      authorized: true,
      updatedWorkoutSessions: updatedSessions,
      updatedRunSessions: updatedRuns,
      unmatchedWorkouts: unmatched,
      importedWatchRuns: unmatchedRuns,
      exportedRunsCount: exportedRunsCount,
      overview: overview,
      message: healthSyncStatus,
    );
  }

  // ─── GOOGLE SIGN-IN & GOOGLE DRIVE BACKUP ───

  Future<void> saveGoogleWebClientId(String clientId) async {
    googleCustomWebClientId = clientId.trim();
    await _saveData();
  }

  Future<GoogleAuthResult> signInWithGoogle({
    bool forceAccountChooser = false,
  }) async {
    isBackingUpToDrive = true;
    googleDriveStatus = 'Signing in with Google...';
    notifyListeners();
    try {
      final result = await GoogleDriveService.instance.signIn(
        customWebClientId: googleCustomWebClientId,
        forceAccountChooser: forceAccountChooser,
      );
      if (result.success && result.profile != null) {
        final prof = result.profile!;
        googleAccountName = prof.displayName;
        googleAccountEmail = prof.email;
        googleAccountPhotoUrl = prof.photoUrl;
        if (prof.localAvatarPath != null) {
          googleLocalAvatarPath = prof.localAvatarPath;
        }
        // Populate profile name automatically if the user has not set one yet
        if ((userName.trim().isEmpty || userName.trim() == 'My Name') &&
            prof.displayName != null &&
            prof.displayName!.trim().isNotEmpty) {
          userName = prof.displayName!.trim();
        }
        // Populate profile image automatically if the user has not set a custom avatar yet
        if ((profileImagePath == null ||
                profileImagePath!.trim().isEmpty ||
                !File(profileImagePath!).existsSync()) &&
            prof.localAvatarPath != null &&
            File(prof.localAvatarPath!).existsSync()) {
          profileImagePath = prof.localAvatarPath;
        }
        googleDriveStatus = 'Signed in as ${prof.email}';
        await _saveData();
      } else {
        googleDriveStatus = result.message;
      }
      return result;
    } finally {
      isBackingUpToDrive = false;
      notifyListeners();
    }
  }

  Future<void> signOutGoogleAccount({bool revokeAccess = false}) async {
    await GoogleDriveService.instance.signOut(disconnectTokens: revokeAccess);
    googleAccountName = null;
    googleAccountEmail = null;
    googleAccountPhotoUrl = null;
    if (profileImagePath != null && profileImagePath == googleLocalAvatarPath) {
      profileImagePath = null;
    }
    googleLocalAvatarPath = null;
    googleDriveStatus = 'Signed out of Google';
    await _saveData();
  }

  Future<GoogleDriveOpResult> backupToGoogleDrive() async {
    if (isBackingUpToDrive) {
      return const GoogleDriveOpResult(
        success: false,
        message: 'Google Drive sync already in progress',
      );
    }
    isBackingUpToDrive = true;
    googleDriveStatus = 'Preparing full backup...';
    notifyListeners();
    try {
      if (!isGoogleSignedIn) {
        final auth = await GoogleDriveService.instance.signIn(
          customWebClientId: googleCustomWebClientId,
        );
        if (!auth.success) {
          googleDriveStatus = auth.message;
          return GoogleDriveOpResult(
            success: false,
            needsOAuthConfig: auth.needsOAuthConfig,
            message: auth.message,
          );
        }
        if (auth.profile != null) {
          googleAccountName = auth.profile!.displayName;
          googleAccountEmail = auth.profile!.email;
          googleAccountPhotoUrl = auth.profile!.photoUrl;
          googleLocalAvatarPath = auth.profile!.localAvatarPath;
        }
      }

      googleDriveStatus = 'Uploading to Google Drive...';
      notifyListeners();
      final Map<String, dynamic> payload = await buildFullBackupPayload();
      final res = await GoogleDriveService.instance.uploadBackup(
        jsonPayload: jsonEncode(payload),
        customWebClientId: googleCustomWebClientId,
      );
      if (res.success) {
        lastDriveBackupTime = res.info?.modifiedTime ?? DateTime.now();
        googleDriveStatus = 'Backed up all workouts, runs & images to Drive';
        await _saveData();
      } else {
        googleDriveStatus = res.message;
      }
      return res;
    } finally {
      isBackingUpToDrive = false;
      notifyListeners();
    }
  }

  Future<GoogleDriveOpResult> restoreFromGoogleDrive() async {
    if (isBackingUpToDrive) {
      return const GoogleDriveOpResult(
        success: false,
        message: 'Google Drive sync already in progress',
      );
    }
    isBackingUpToDrive = true;
    googleDriveStatus = 'Downloading backup from Google Drive...';
    notifyListeners();
    try {
      if (!isGoogleSignedIn) {
        final auth = await GoogleDriveService.instance.signIn(
          customWebClientId: googleCustomWebClientId,
        );
        if (!auth.success) {
          googleDriveStatus = auth.message;
          return GoogleDriveOpResult(
            success: false,
            needsOAuthConfig: auth.needsOAuthConfig,
            message: auth.message,
          );
        }
        if (auth.profile != null) {
          googleAccountName = auth.profile!.displayName;
          googleAccountEmail = auth.profile!.email;
          googleAccountPhotoUrl = auth.profile!.photoUrl;
          googleLocalAvatarPath = auth.profile!.localAvatarPath;
        }
      }

      final res = await GoogleDriveService.instance.downloadLatestBackup(
        customWebClientId: googleCustomWebClientId,
      );
      if (!res.success || res.payloadJson == null) {
        googleDriveStatus = res.message;
        return res;
      }

      final dynamic decoded = jsonDecode(res.payloadJson!);
      if (decoded is! Map<String, dynamic>) {
        googleDriveStatus = 'Invalid Drive backup file format';
        return GoogleDriveOpResult(success: false, message: googleDriveStatus);
      }

      await restoreFullBackupPayload(decoded);
      lastDriveBackupTime = res.info?.modifiedTime ?? DateTime.now();
      googleDriveStatus = 'Restored all workouts, runs & images from Drive';
      await _saveData();
      return res;
    } catch (e) {
      googleDriveStatus = 'Restore failed: $e';
      return GoogleDriveOpResult(success: false, message: googleDriveStatus);
    } finally {
      isBackingUpToDrive = false;
      notifyListeners();
    }
  }

  // ─── EXPORT/IMPORT (LOSSLESS LOCAL + CLOUD SHARED PAYLOAD) ───

  Future<Map<String, dynamic>> buildFullBackupPayload() async {
    final Map<String, dynamic> backup = {
      'backupVersion': 2,
      'exportedAt': DateTime.now().toIso8601String(),
      'userName': userName,
      'isDarkMode': isDarkMode,
      'isKg': isKg,
      'isFirstLaunch': isFirstLaunch,
      'useMaterialYou': _useMaterialYou,
      'themePresetId': _themePresetId,
      'appIconId': appIconId,
      'frostedBlurEnabled': frostedBlurEnabled,
      'blurIntensity': blurIntensity,
      'customThemeColor': _customThemeColor.toARGB32(),
      'customColorHistory': _customColorHistory,
      'liveIndicatorColorValue': _liveIndicatorColorValue,
      'exerciseProgress': exerciseProgress.map(
        (k, v) => MapEntry(k, v.map((e) => e.toJson()).toList()),
      ),
      'showTodaysWorkout': showTodaysWorkout,
      'showCalendar': showCalendar,
      'showTimer': showTimer,
      'showQuote': showQuote,
      'customQuote': customQuote,
      'homeWidgetOrder': homeWidgetOrder,
      'sessionHistory': sessionHistory.map((s) => s.toJson()).toList(),
      if (activeSession != null) 'activeSession': activeSession!.toJson(),
      'gymDays': (gymDays.toList()..sort()),
      'gymDayColorValue': gymDayColorValue,
      'measurementCategories':
          measurementCategories.map((c) => c.toJson()).toList(),
      'measurementHistory': measurementHistory.map(
        (k, v) => MapEntry(k, v.map((r) => r.toJson()).toList()),
      ),
      'measurementReminderDays': measurementReminderDays,
      if (lastMeasurementDate != null)
        'lastMeasurementDate': lastMeasurementDate!.toIso8601String(),
      'runHistory': runHistory.map((r) => r.toJson()).toList(),
      'runUseMiles': runUseMiles,
      'runMapConsentAccepted': runMapConsentAccepted,
      'runMapEnabled': runMapEnabled,
      'runLocationEnabled': runLocationEnabled,
      'runMapProvider': runMapProvider,
      'runMapColorId': runMapColorId,
      'runMapCustomColorValue': runMapCustomColorValue,
      'runTargetDistanceKm': runTargetDistanceKm,
      if (profileWeightKg != null) 'profileWeightKg': profileWeightKg,
      if (profileHeightCm != null) 'profileHeightCm': profileHeightCm,
      if (profileAge != null) 'profileAge': profileAge,
      'profileSex': profileSex,
      'healthConnectEnabled': healthConnectEnabled,
      'autoSyncRunsToHealth': autoSyncRunsToHealth,
      if (lastHealthSyncTime != null)
        'lastHealthSyncTime': lastHealthSyncTime!.toIso8601String(),
      if (googleAccountName != null) 'googleAccountName': googleAccountName,
      if (googleAccountEmail != null) 'googleAccountEmail': googleAccountEmail,
      if (googleAccountPhotoUrl != null)
        'googleAccountPhotoUrl': googleAccountPhotoUrl,
      if (runCartoApiKey.isNotEmpty) 'runCartoApiKey': runCartoApiKey,
    };

    final String? avatarPath = effectiveProfileImagePath;
    if (avatarPath != null && File(avatarPath).existsSync()) {
      backup['profileImageBase64'] =
          base64Encode(await File(avatarPath).readAsBytes());
    }

    final List<Map<String, dynamic>> daysBackup = <Map<String, dynamic>>[];
    for (final day in days) {
      final dayJson = day.toJson();
      if (day.imagePath != null && File(day.imagePath!).existsSync()) {
        dayJson['imageBase64'] =
            base64Encode(await File(day.imagePath!).readAsBytes());
      }
      daysBackup.add(dayJson);
    }
    backup['days'] = daysBackup;
    return backup;
  }

  Future<bool> restoreFullBackupPayload(
    Map<String, dynamic> backup, {
    String? overrideDocumentsDir,
  }) async {
    final String docsPath =
        overrideDocumentsDir ?? (await getApplicationDocumentsDirectory()).path;

    userName = backup['userName']?.toString() ?? 'My Name';
    isDarkMode = backup['isDarkMode'] as bool? ?? true;
    isKg = backup['isKg'] as bool? ?? false;
    isFirstLaunch = backup['isFirstLaunch'] as bool? ?? false;
    _useMaterialYou = backup['useMaterialYou'] as bool? ?? false;

    showTodaysWorkout = backup['showTodaysWorkout'] as bool? ?? true;
    showCalendar = backup['showCalendar'] as bool? ?? true;
    showTimer = backup['showTimer'] as bool? ?? true;
    showQuote = backup['showQuote'] as bool? ?? false;
    customQuote = backup['customQuote']?.toString() ??
        'Push harder than yesterday.';
    homeWidgetOrder = backup['homeWidgetOrder'] != null
        ? List<String>.from(backup['homeWidgetOrder'] as List)
        : ['calendar', 'timer', 'quote'];

    if (backup['themePresetId'] is String) {
      _themePresetId = backup['themePresetId'] as String;
    } else {
      _themePresetId = 'default_black';
    }
    if (backup['appIconId'] is String) {
      appIconId = AppIconService.normalizeIconId(backup['appIconId'] as String);
      unawaited(AppIconService.setAppIcon(appIconId));
    }
    if (backup['frostedBlurEnabled'] is bool) {
      frostedBlurEnabled = backup['frostedBlurEnabled'] as bool;
    }
    if (backup['blurIntensity'] is num) {
      blurIntensity = (backup['blurIntensity'] as num).toDouble().clamp(0.15, 1.0);
    }
    if (backup['customThemeColor'] != null) {
      _customThemeColor = Color((backup['customThemeColor'] as num).toInt());
    }
    if (backup['customColorHistory'] != null) {
      _customColorHistory = (backup['customColorHistory'] as List)
          .map((e) => (e as num).toInt())
          .toList();
    }
    if (backup['liveIndicatorColorValue'] != null) {
      _liveIndicatorColorValue =
          (backup['liveIndicatorColorValue'] as num).toInt();
    }

    if (backup['exerciseProgress'] is Map) {
      final Map<String, dynamic> epMap =
          Map<String, dynamic>.from(backup['exerciseProgress'] as Map);
      exerciseProgress = epMap.map(
        (k, v) => MapEntry(
          k,
          (v as List)
              .map((e) => WeightRecord.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList(),
        ),
      );
    }

    if (backup['sessionHistory'] is List) {
      sessionHistory = (backup['sessionHistory'] as List)
          .map((s) => WorkoutSession.fromJson(Map<String, dynamic>.from(s as Map)))
          .toList();
    }
    if (backup['activeSession'] is Map) {
      activeSession = WorkoutSession.fromJson(
        Map<String, dynamic>.from(backup['activeSession'] as Map),
      );
    }

    if (backup['gymDays'] is List) {
      gymDays = (backup['gymDays'] as List)
          .map((e) => e.toString())
          .where((s) => parseGymDateKey(s) != null)
          .toSet();
    }
    if (backup['gymDayColorValue'] is num) {
      gymDayColorValue = (backup['gymDayColorValue'] as num).toInt();
    }

    if (backup['measurementCategories'] is List) {
      measurementCategories = (backup['measurementCategories'] as List)
          .map((c) =>
              MeasurementCategory.fromJson(Map<String, dynamic>.from(c as Map)))
          .toList();
    }
    if (backup['measurementHistory'] is Map) {
      final Map<String, dynamic> mhMap =
          Map<String, dynamic>.from(backup['measurementHistory'] as Map);
      measurementHistory = mhMap.map(
        (k, v) => MapEntry(
          k,
          (v as List)
              .map((r) =>
                  MeasurementRecord.fromJson(Map<String, dynamic>.from(r as Map)))
              .toList(),
        ),
      );
    }
    if (backup['measurementReminderDays'] != null) {
      measurementReminderDays =
          (backup['measurementReminderDays'] as num).toInt();
    }
    if (backup['lastMeasurementDate'] != null) {
      lastMeasurementDate =
          DateTime.tryParse(backup['lastMeasurementDate'].toString());
    }
    measurementRevision++;

    if (backup['runHistory'] is List) {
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
    if (backup['runLocationEnabled'] != null) {
      runLocationEnabled = backup['runLocationEnabled'] as bool;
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
      runMapCustomColorValue =
          (backup['runMapCustomColorValue'] as num).toInt();
    }
    if (backup['runTargetDistanceKm'] != null) {
      runTargetDistanceKm =
          (backup['runTargetDistanceKm'] as num).toDouble();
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
    if (backup['healthConnectEnabled'] != null) {
      healthConnectEnabled = backup['healthConnectEnabled'] as bool;
    }
    if (backup['autoSyncRunsToHealth'] != null) {
      autoSyncRunsToHealth = backup['autoSyncRunsToHealth'] as bool;
    }
    if (backup['lastHealthSyncTime'] != null) {
      lastHealthSyncTime =
          DateTime.tryParse(backup['lastHealthSyncTime'].toString());
    }
    if (backup['googleAccountName'] != null) {
      googleAccountName = backup['googleAccountName']?.toString();
    }
    if (backup['googleAccountEmail'] != null) {
      googleAccountEmail = backup['googleAccountEmail']?.toString();
    }
    if (backup['googleAccountPhotoUrl'] != null) {
      googleAccountPhotoUrl = backup['googleAccountPhotoUrl']?.toString();
    }

    if (backup['profileImageBase64'] is String &&
        (backup['profileImageBase64'] as String).isNotEmpty) {
      final File imgFile =
          File('$docsPath/profile_${DateTime.now().millisecondsSinceEpoch}.jpg');
      await imgFile.writeAsBytes(
        base64Decode(backup['profileImageBase64'] as String),
      );
      profileImagePath = imgFile.path;
    }

    if (backup['days'] is List) {
      final List<WorkoutDay> importedDays = <WorkoutDay>[];
      int daySeq = 0;
      for (final raw in backup['days'] as List) {
        final Map<String, dynamic> d =
            Map<String, dynamic>.from(raw as Map);
        if (d['imageBase64'] is String &&
            (d['imageBase64'] as String).isNotEmpty) {
          final String safeId =
              (d['id']?.toString() ?? 'day_$daySeq').replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
          final File imgFile = File(
            '$docsPath/day_${safeId}_${DateTime.now().millisecondsSinceEpoch}_$daySeq.jpg',
          );
          await imgFile.writeAsBytes(base64Decode(d['imageBase64'] as String));
          d['imagePath'] = imgFile.path;
        }
        importedDays.add(WorkoutDay.fromJson(d));
        daySeq++;
      }
      days = importedDays;
    }

    _sortDays();
    await _saveData();
    return true;
  }

  Future<void> exportData() async {
    try {
      final Map<String, dynamic> backup = await buildFullBackupPayload();
      final String backupData = jsonEncode(backup);

      try {
        final Uint8List fileBytes = Uint8List.fromList(utf8.encode(backupData));
        final String? outputFile = await FilePicker.saveFile(
          dialogTitle: 'Save Workout Backup',
          fileName: 'WorkoutBackup.json',
          bytes: fileBytes,
        );

        if (outputFile != null) {
          try {
            final File file = File(outputFile);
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
      debugPrint('Error exporting data: $e');
    }
  }

  Future<void> importData() async {
    try {
      final FilePickerResult? result =
          await FilePicker.pickFiles(type: FileType.any);

      if (result != null && result.files.single.path != null) {
        final File file = File(result.files.single.path!);
        final String content = await file.readAsString();
        final Map<String, dynamic> backup =
            Map<String, dynamic>.from(jsonDecode(content) as Map);
        await restoreFullBackupPayload(backup);
      }
    } catch (e) {
      debugPrint('Error importing data: $e');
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

  Future<void> _saveData() {
    notifyListeners();
    if (_activeSaveFuture != null) {
      _saveRequestedAgain = true;
      return _activeSaveFuture!;
    }
    final future = _saveDataQueue();
    _activeSaveFuture = future;
    future.whenComplete(() {
      if (identical(_activeSaveFuture, future)) {
        _activeSaveFuture = null;
      }
    });
    return future;
  }

  Future<void> _saveDataQueue() async {
    do {
      _saveRequestedAgain = false;
      await _persistPrefsImpl();
    } while (_saveRequestedAgain);
  }

  Future<void> _persistPrefsImpl() async {
    final prefs = _prefs ??= await SharedPreferences.getInstance();
    
    await prefs.setBool('is_first_launch', isFirstLaunch);
    await prefs.setBool('is_dark_mode', isDarkMode);
    await prefs.setBool('is_kg', isKg); 
    await prefs.setString('user_name', userName);
    await prefs.setBool('use_material_you', _useMaterialYou);
    await prefs.setString('theme_preset', _themePresetId);
    await prefs.setString('app_icon_id', appIconId);
    await prefs.setBool('frosted_blur_enabled', frostedBlurEnabled);
    await prefs.setDouble('blur_intensity', blurIntensity);
    await prefs.setInt('custom_theme_color', _customThemeColor.toARGB32());
    await prefs.setString('custom_color_history', jsonEncode(_customColorHistory)); 
    await prefs.setInt('live_indicator_color', _liveIndicatorColorValue);
    
    await prefs.setBool('show_todays_workout', showTodaysWorkout);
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

    // Save gym attendance days
    final List<String> sortedGymDays = gymDays.toList()..sort();
    await prefs.setStringList('gym_days', sortedGymDays);
    await prefs.setInt('gym_day_color', gymDayColorValue);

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
    await prefs.setBool('health_connect_enabled', healthConnectEnabled);
    await prefs.setBool('auto_sync_runs_to_health', autoSyncRunsToHealth);
    await prefs.setStringList('exported_hc_run_ids', _exportedRunIds.toList());
    if (lastHealthSyncTime != null) {
      await prefs.setString('last_health_sync_time', lastHealthSyncTime!.toIso8601String());
    } else {
      await prefs.remove('last_health_sync_time');
    }

    if (googleAccountName != null) {
      await prefs.setString('google_account_name', googleAccountName!);
    } else {
      await prefs.remove('google_account_name');
    }
    if (googleAccountEmail != null) {
      await prefs.setString('google_account_email', googleAccountEmail!);
    } else {
      await prefs.remove('google_account_email');
    }
    if (googleAccountPhotoUrl != null) {
      await prefs.setString('google_account_photo_url', googleAccountPhotoUrl!);
    } else {
      await prefs.remove('google_account_photo_url');
    }
    if (googleLocalAvatarPath != null) {
      await prefs.setString('google_local_avatar_path', googleLocalAvatarPath!);
    } else {
      await prefs.remove('google_local_avatar_path');
    }
    await prefs.setString('google_custom_web_client_id', googleCustomWebClientId);
    if (lastDriveBackupTime != null) {
      await prefs.setString('last_drive_backup_time', lastDriveBackupTime!.toIso8601String());
    } else {
      await prefs.remove('last_drive_backup_time');
    }

    // Update Android home screen widgets with latest data
    HomeWidgetService.updateAllWidgets(this);
  }

  Future<void> loadData() {
    final inFlight = _activeLoadFuture;
    if (inFlight != null) return inFlight;
    final future = _loadDataImpl();
    _activeLoadFuture = future;
    future.whenComplete(() {
      if (identical(_activeLoadFuture, future)) {
        _activeLoadFuture = null;
      }
    });
    return future;
  }

  Future<void> _loadDataImpl() async {
    final prefs = _prefs ??= await SharedPreferences.getInstance();
    
    isFirstLaunch = prefs.getBool('is_first_launch') ?? true; 
    isDarkMode = prefs.getBool('is_dark_mode') ?? true;
    isKg = prefs.getBool('is_kg') ?? false; 
    userName = prefs.getString('user_name') ?? "My Name";
    profileImagePath = prefs.getString('profile_image');
    
    _useMaterialYou = prefs.getBool('use_material_you') ?? false;
    _themePresetId = prefs.getString('theme_preset') ?? 'default_black';
    final storedIconId = prefs.getString('app_icon_id');
    appIconId = storedIconId != null
        ? AppIconService.normalizeIconId(storedIconId)
        : await AppIconService.getAppIcon();
    frostedBlurEnabled = prefs.getBool('frosted_blur_enabled') ?? false;
    blurIntensity = (prefs.getDouble('blur_intensity') ?? 0.55).clamp(0.15, 1.0);
    
    showTodaysWorkout = prefs.getBool('show_todays_workout') ?? true;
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

    // Load gym attendance days
    gymDays = (prefs.getStringList('gym_days') ?? const <String>[])
        .where((s) => parseGymDateKey(s) != null)
        .toSet();
    gymDayColorValue = prefs.getInt('gym_day_color') ?? 0;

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
    healthConnectEnabled = prefs.getBool('health_connect_enabled') ?? false;
    autoSyncRunsToHealth = prefs.getBool('auto_sync_runs_to_health') ?? false;
    _exportedRunIds = (prefs.getStringList('exported_hc_run_ids') ?? []).toSet();
    final String? lastSyncStr = prefs.getString('last_health_sync_time');
    if (lastSyncStr != null) {
      lastHealthSyncTime = DateTime.tryParse(lastSyncStr);
    }

    googleAccountName = prefs.getString('google_account_name');
    googleAccountEmail = prefs.getString('google_account_email');
    googleAccountPhotoUrl = prefs.getString('google_account_photo_url');
    googleLocalAvatarPath = prefs.getString('google_local_avatar_path');
    googleCustomWebClientId = prefs.getString('google_custom_web_client_id') ?? '';
    final String? lastDriveStr = prefs.getString('last_drive_backup_time');
    if (lastDriveStr != null) {
      lastDriveBackupTime = DateTime.tryParse(lastDriveStr);
    }

    notifyListeners();

    // Sync data to Android home screen widgets on load
    HomeWidgetService.updateAllWidgets(this);
  }

  @override
  void dispose() {
    _autoHealthSyncTimer?.cancel();
    super.dispose();
  }
}
