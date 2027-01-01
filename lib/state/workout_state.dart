import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/workout_models.dart';
import '../models/nutrition_models.dart';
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
  String? _profileImagePath;
  String? get profileImagePath => _profileImagePath;
  set profileImagePath(String? value) {
    if (_profileImagePath == value) return;
    _profileImagePath = value;
    _hasResolvedAvatarPath = false;
  }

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
  List<Color>? _cachedCustomColorHistory;
  List<Color> get customColorHistory =>
      _cachedCustomColorHistory ??=
          List<Color>.unmodifiable(_customColorHistory.map((v) => Color(v)));

  Map<String, List<WeightRecord>> exerciseProgress = {};

  // Home widget toggles and order
  bool calendarSortEnabled = true;
  bool showCalendar = true;
  bool showTimer = true;
  bool showQuote = false; // Now turned off by default
  String customQuote = "Push harder than yesterday.";
  List<String> homeWidgetOrder = ['calendar', 'timer', 'quote']; // Quote is now at the bottom

  // ─── NAVIGATION BAR PAGE VISIBILITY & ORDER ───
  static const List<String> defaultNavTabOrder = [
    'home',
    'running',
    'nutrition',
    'measurements',
    'progress',
  ];
  List<String> navTabOrder = List<String>.from(defaultNavTabOrder);
  bool showRunningTab = true;
  bool showNutritionTab = true;
  bool showMeasurementsTab = true;
  bool showProgressTab = true;

  // ─── FOOD CALORIES & NUTRITION (100% OFFLINE) ───
  NutritionSettings nutritionSettings = const NutritionSettings();
  List<FoodLogEntry> foodLogs = [];
  List<FoodItem> customFoods = [];
  Map<String, int> waterLogs = {};
  static const int _maxFoodLogs = 20000;
  static const int _maxCustomFoods = 2000;
  static const int _maxWaterLogDays = 3650;

  // ─── MULTI-PROVIDER AI ASSISTANT (OFFLINE BY DEFAULT, API KEYS NEVER BACKED UP) ───
  bool aiAgentEnabled = false;
  bool aiConsentAccepted = false;
  bool hasSeenFlexIntro = false;
  String geminiApiKey = '';
  String openaiApiKey = '';
  String claudeApiKey = '';
  String deepseekApiKey = '';
  String geminiModel = 'gemini-3.8-flash';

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
  bool autoSyncNutritionToHealth = false;
  DateTime? lastHealthSyncTime;
  TodayHealthOverview? todayHealthOverview;
  bool isSyncingHealth = false;
  String healthSyncStatus = '';
  Set<String> _exportedRunIds = <String>{};
  Set<String> _exportedFoodLogIds = <String>{};
  Timer? _autoHealthSyncTimer;

  // ─── GOOGLE ACCOUNT & GOOGLE DRIVE BACKUP ───
  String? googleAccountName;
  String? googleAccountEmail;
  String? googleAccountPhotoUrl;
  String? _googleLocalAvatarPath;
  String? get googleLocalAvatarPath => _googleLocalAvatarPath;
  set googleLocalAvatarPath(String? value) {
    if (_googleLocalAvatarPath == value) return;
    _googleLocalAvatarPath = value;
    _hasResolvedAvatarPath = false;
  }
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

  static const int _maxBackupFileBytes = 25 * 1024 * 1024; // 25 MB
  static const int _maxBackupImageBytes = 5 * 1024 * 1024; // 5 MB
  static const int _maxBackupDays = 500;
  static const int _maxBackupListItems = 20000;
  static final RegExp _unsafeIdCharRe = RegExp(r'[^A-Za-z0-9_-]');

  String? _cachedEffectiveProfileImagePath;
  bool _hasResolvedAvatarPath = false;

  void _refreshEffectiveProfileImagePath() {
    String? candidate;
    if (profileImagePath != null && profileImagePath!.trim().isNotEmpty) {
      candidate = profileImagePath;
    } else if (googleLocalAvatarPath != null &&
        googleLocalAvatarPath!.trim().isNotEmpty) {
      candidate = googleLocalAvatarPath;
    }
    _hasResolvedAvatarPath = true;
    if (candidate == null) {
      _cachedEffectiveProfileImagePath = null;
      return;
    }
    try {
      if (File(candidate).existsSync()) {
        _cachedEffectiveProfileImagePath = candidate;
      } else if (candidate == profileImagePath &&
          googleLocalAvatarPath != null &&
          googleLocalAvatarPath!.trim().isNotEmpty &&
          File(googleLocalAvatarPath!).existsSync()) {
        _cachedEffectiveProfileImagePath = googleLocalAvatarPath;
      } else {
        _cachedEffectiveProfileImagePath = null;
      }
    } catch (_) {
      _cachedEffectiveProfileImagePath = null;
    }
  }

  /// Shows the user's local custom avatar when set, otherwise falls back to downloaded Gmail avatar.
  String? get effectiveProfileImagePath {
    if (!_hasResolvedAvatarPath) {
      _refreshEffectiveProfileImagePath();
    }
    return _cachedEffectiveProfileImagePath;
  }

  bool _looksLikeImageBytes(List<int> bytes) {
    if (bytes.length < 12) return false;
    if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) return true; // JPEG
    if (bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47) return true; // PNG
    if (bytes[0] == 0x52 && bytes[1] == 0x49 && bytes[2] == 0x46 && bytes[3] == 0x46 &&
        bytes[8] == 0x57 && bytes[9] == 0x45 && bytes[10] == 0x42 && bytes[11] == 0x50) {
      return true; // WebP
    }
    return false;
  }

  bool _isPathInsideDir(String filePath, String rootDirPath) {
    try {
      final String resolvedRoot = Directory(rootDirPath).resolveSymbolicLinksSync();
      final String resolvedFile = File(filePath).resolveSymbolicLinksSync();
      final String sep = Platform.pathSeparator;
      final String normalizedRoot =
          resolvedRoot.endsWith(sep) ? resolvedRoot : '$resolvedRoot$sep';
      return resolvedFile.toLowerCase().startsWith(normalizedRoot.toLowerCase());
    } catch (_) {
      return false;
    }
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
  Timer? _debounceSaveTimer;
  bool _dirtyPrefs = true;
  bool _dirtyDays = true;
  bool _dirtyProgress = true;
  bool _dirtySessions = true;
  bool _dirtyMeasurements = true;
  bool _dirtyRuns = true;
  bool _dirtyNutrition = true;
  bool _dirtyWidgets = true;

  void _markAllDirty() {
    _dirtyPrefs = true;
    _dirtyDays = true;
    _dirtyProgress = true;
    _dirtySessions = true;
    _dirtyMeasurements = true;
    _dirtyRuns = true;
    _dirtyNutrition = true;
    _dirtyWidgets = true;
  }

  void _saveNutrition() {
    _dirtyNutrition = true;
    _saveData();
  }

  void _savePrefsOnlyDebounced({bool widgets = false}) {
    _dirtyPrefs = true;
    if (widgets) _dirtyWidgets = true;
    notifyListeners();
    _debounceSaveTimer?.cancel();
    _debounceSaveTimer = Timer(const Duration(milliseconds: 250), () {
      _saveData(notify: false);
    });
  }

  void _savePrefsOnly({bool widgets = false}) {
    _dirtyPrefs = true;
    if (widgets) _dirtyWidgets = true;
    _saveData();
  }

  WorkoutState() {
    loadData();
  }

  void completeFirstLaunch() {
    isFirstLaunch = false;
    _savePrefsOnly();
  }

  void toggleTheme() {
    isDarkMode = !isDarkMode;
    _savePrefsOnly();
  }

  void setDarkMode(bool value) {
    isDarkMode = value;
    _savePrefsOnly();
  }

  void toggleWeightUnit() {
    isKg = !isKg;
    _savePrefsOnly();
  }

  void updateUserName(String name) {
    userName = name;
    _savePrefsOnly(widgets: true);
  }

  void updateProfileImage(String? path) {
    profileImagePath = path;
    _refreshEffectiveProfileImagePath();
    _savePrefsOnly();
  }

  void toggleMaterialYou() {
    _useMaterialYou = !_useMaterialYou;
    _savePrefsOnly();
  }

  void toggleFrostedBlur() {
    frostedBlurEnabled = !frostedBlurEnabled;
    _savePrefsOnly();
  }

  void setBlurIntensity(double value) {
    final double clamped = value.clamp(0.15, 1.0);
    if ((blurIntensity - clamped).abs() < 0.005) return;
    blurIntensity = clamped;
    _savePrefsOnlyDebounced();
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
    _savePrefsOnly();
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
    _cachedCustomColorHistory = null;

    _savePrefsOnlyDebounced();
  }

  void toggleCalendarSort() {
    calendarSortEnabled = !calendarSortEnabled;
    _savePrefsOnly();
  }

  static List<String> normalizeNavTabOrder(Iterable<String> raw) {
    final Set<String> seen = <String>{};
    final List<String> out = <String>[];
    for (final item in raw) {
      if (defaultNavTabOrder.contains(item) && seen.add(item)) {
        out.add(item);
      }
    }
    for (final requiredId in defaultNavTabOrder) {
      if (seen.add(requiredId)) out.add(requiredId);
    }
    return out;
  }

  void reorderNavTabs(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= navTabOrder.length) return;
    if (oldIndex < newIndex) newIndex -= 1;
    final int target = newIndex.clamp(0, navTabOrder.length - 1);
    final String item = navTabOrder.removeAt(oldIndex);
    navTabOrder.insert(target, item);
    _savePrefsOnly();
  }

  void toggleCalendar() {
    showCalendar = !showCalendar;
    _savePrefsOnly();
  }

  void toggleTimer() {
    showTimer = !showTimer;
    _savePrefsOnly();
  }

  void toggleQuote() {
    showQuote = !showQuote;
    _savePrefsOnly();
  }

  void updateCustomQuote(String quote) {
    customQuote = quote;
    _savePrefsOnly();
  }

  void reorderHomeWidgets(int oldIndex, int newIndex) {
    if (oldIndex < newIndex) newIndex -= 1;
    final item = homeWidgetOrder.removeAt(oldIndex);
    homeWidgetOrder.insert(newIndex, item);
    _savePrefsOnly();
  }

  void toggleRunningTab() {
    showRunningTab = !showRunningTab;
    _savePrefsOnly();
  }

  void toggleNutritionTab() {
    showNutritionTab = !showNutritionTab;
    _savePrefsOnly();
  }

  void toggleMeasurementsTab() {
    showMeasurementsTab = !showMeasurementsTab;
    _savePrefsOnly();
  }

  // ─── NUTRITION TRACKER API ───

  List<FoodLogEntry> foodLogsForDate(DateTime date) {
    final String key = CalorieCalculator.dateKey(date);
    return foodLogs.where((e) => e.dateKey == key).toList();
  }

  NutritionDayTotals nutritionTotalsForDate(DateTime date) {
    final String key = CalorieCalculator.dateKey(date);
    int kcal = 0;
    double protein = 0.0;
    double carbs = 0.0;
    double fat = 0.0;
    for (final entry in foodLogs) {
      if (entry.dateKey != key) continue;
      kcal += entry.calories;
      protein += entry.protein;
      carbs += entry.carbs;
      fat += entry.fat;
    }
    return NutritionDayTotals(
      calories: kcal,
      protein: protein,
      carbs: carbs,
      fat: fat,
    );
  }

  /// Sums recorded run calories and synced active workout calories on [date].
  int burnedCaloriesForDate(DateTime date) {
    final String key = CalorieCalculator.dateKey(date);
    int total = 0;
    for (final run in runHistory) {
      if (CalorieCalculator.dateKey(run.startTime) == key) {
        total += run.healthData?.activeCalories ?? run.calories;
      }
    }
    for (final session in sessionHistory) {
      if (CalorieCalculator.dateKey(session.startTime) == key) {
        total += session.healthData?.activeCalories ?? 0;
      }
    }
    return total;
  }

  CaloriePlan computeCaloriePlan() {
    final bool estimated =
        profileWeightKg == null || profileHeightCm == null || profileAge == null;
    return CalorieCalculator.computePlan(
      weightKg: effectiveWeightKg,
      heightCm: profileHeightCm ?? 170.0,
      age: profileAge ?? 25,
      sex: profileSex,
      settings: nutritionSettings,
      usingEstimatedProfile: estimated,
    );
  }

  int waterMlForDate(DateTime date) {
    final String key = CalorieCalculator.dateKey(date);
    return waterLogs[key] ?? 0;
  }

  void addWater(DateTime date, int deltaMl) {
    final int next = (waterMlForDate(date) + deltaMl).clamp(0, 20000);
    setWaterForDate(date, next);
  }

  void setWaterForDate(DateTime date, int ml) {
    final String key = CalorieCalculator.dateKey(date);
    final int clamped = ml.clamp(0, 20000);
    if (clamped == 0) {
      waterLogs.remove(key);
    } else {
      if (!waterLogs.containsKey(key) && waterLogs.length >= _maxWaterLogDays) {
        final oldestKey = (waterLogs.keys.toList()..sort()).first;
        waterLogs.remove(oldestKey);
      }
      waterLogs[key] = clamped;
    }
    _saveNutrition();
  }

  void updateNutritionSettings(NutritionSettings next) {
    nutritionSettings = next;
    _saveNutrition();
  }

  void addFoodLog(FoodLogEntry entry) {
    if (foodLogs.length >= _maxFoodLogs) {
      foodLogs.removeAt(0);
    }
    foodLogs.add(entry);
    _saveNutrition();
    if (healthConnectEnabled && autoSyncNutritionToHealth) {
      unawaited(_pushSingleFoodLogToHealthConnect(entry));
    }
  }

  void updateFoodLog(FoodLogEntry updated) {
    final int idx = foodLogs.indexWhere((e) => e.id == updated.id);
    if (idx < 0) return;
    foodLogs[idx] = updated;
    _exportedFoodLogIds.remove(updated.id);
    _saveNutrition();
    if (healthConnectEnabled && autoSyncNutritionToHealth) {
      unawaited(_pushSingleFoodLogToHealthConnect(updated));
    }
  }

  void commitBulkNutritionChanges() {
    _saveNutrition();
    if (healthConnectEnabled && autoSyncNutritionToHealth) {
      unawaited(syncPendingNutritionToHealthConnect());
    }
  }

  void commitBulkRunChanges() {
    _dirtyRuns = true;
    _saveData();
  }

  Future<void> _pushSingleFoodLogToHealthConnect(FoodLogEntry entry) async {
    if (_exportedFoodLogIds.contains(entry.id)) return;
    final ok =
        await HealthSyncService.instance.writeFoodLogToHealthConnect(entry);
    if (ok) {
      _exportedFoodLogIds.add(entry.id);
      _savePrefsOnly();
    }
  }

  Future<int> syncPendingNutritionToHealthConnect() async {
    if (!healthConnectEnabled || !autoSyncNutritionToHealth) return 0;
    final bool canWrite =
        await HealthSyncService.instance.hasNutritionWritePermissions();
    if (!canWrite) return 0;
    int exported = 0;
    final DateTime cutoff = DateTime.now().subtract(const Duration(days: 30));
    for (final entry in foodLogs) {
      if (_exportedFoodLogIds.contains(entry.id)) continue;
      if (entry.loggedAt.isBefore(cutoff)) continue;
      final ok = await HealthSyncService.instance.writeFoodLogToHealthConnect(
        entry,
        skipPermissionCheck: true,
      );
      if (ok) {
        _exportedFoodLogIds.add(entry.id);
        exported++;
      }
    }
    if (exported > 0) {
      _savePrefsOnly();
    }
    return exported;
  }

  Future<void> setAutoSyncNutritionToHealth(bool enabled) async {
    if (enabled) {
      final bool granted =
          await HealthSyncService.instance.requestNutritionWritePermissions();
      if (!granted) {
        healthSyncStatus = 'Nutrition write permission not granted';
        notifyListeners();
        return;
      }
    }
    autoSyncNutritionToHealth = enabled;
    await _saveData();
    if (enabled && healthConnectEnabled) {
      unawaited(syncPendingNutritionToHealthConnect());
    }
  }

  void deleteFoodLog(String id) {
    final int before = foodLogs.length;
    foodLogs.removeWhere((e) => e.id == id);
    if (foodLogs.length != before) {
      _saveNutrition();
    }
  }

  void addCustomFood(FoodItem food) {
    if (customFoods.length >= _maxCustomFoods) {
      customFoods.removeAt(0);
    }
    customFoods.add(food);
    _saveNutrition();
  }

  void deleteCustomFood(String id) {
    final int before = customFoods.length;
    customFoods.removeWhere((f) => f.id == id);
    if (customFoods.length != before) {
      _saveNutrition();
    }
  }

  void toggleProgressTab() {
    showProgressTab = !showProgressTab;
    _savePrefsOnly();
  }

  void enableAiAgentWithConsent() {
    aiConsentAccepted = true;
    aiAgentEnabled = true;
    _savePrefsOnly();
  }

  void disableAiAgent() {
    aiAgentEnabled = false;
    _savePrefsOnly();
  }

  void markFlexIntroSeen() {
    if (hasSeenFlexIntro) return;
    hasSeenFlexIntro = true;
    _savePrefsOnly();
  }

  void setGeminiApiKey(String key) {
    geminiApiKey = key.trim();
    _savePrefsOnly();
  }

  void clearGeminiApiKey() {
    geminiApiKey = '';
    _savePrefsOnly();
  }

  void setOpenaiApiKey(String key) {
    openaiApiKey = key.trim();
    _savePrefsOnly();
  }

  void clearOpenaiApiKey() {
    openaiApiKey = '';
    _savePrefsOnly();
  }

  void setClaudeApiKey(String key) {
    claudeApiKey = key.trim();
    _savePrefsOnly();
  }

  void clearClaudeApiKey() {
    claudeApiKey = '';
    _savePrefsOnly();
  }

  void setDeepseekApiKey(String key) {
    deepseekApiKey = key.trim();
    _savePrefsOnly();
  }

  void clearDeepseekApiKey() {
    deepseekApiKey = '';
    _savePrefsOnly();
  }

  String apiKeyForProviderId(String providerId) => switch (providerId) {
        'openai' => openaiApiKey,
        'claude' => claudeApiKey,
        'deepseek' => deepseekApiKey,
        _ => geminiApiKey,
      };

  bool get hasAnyAiApiKey =>
      geminiApiKey.trim().isNotEmpty ||
      openaiApiKey.trim().isNotEmpty ||
      claudeApiKey.trim().isNotEmpty ||
      deepseekApiKey.trim().isNotEmpty;

  void setGeminiModel(String model) {
    geminiModel = model.trim().isNotEmpty ? model.trim() : 'gemini-3.8-flash';
    _savePrefsOnly();
  }

  void commitBulkWorkoutChanges() {
    _sortDays();
    _markAllDirty();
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
    if (weekday < 1 || weekday > 7) return '';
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
    return nextState;
  }

  void setGymDay(DateTime date, bool marked) {
    final String key = formatGymDateKey(date);
    final bool changed = marked ? gymDays.add(key) : gymDays.remove(key);
    if (!changed) return;
    _saveData();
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
    _savePrefsOnly();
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
    if (!value.isFinite) return '0';
    final double clamped = value.clamp(-1e9, 1e9).toDouble();
    final double rounded = (clamped * 10.0).round() / 10.0;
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

  void setProfileSex(String sex) {
    final normalized = (sex == 'male' || sex == 'female') ? sex : 'unspecified';
    if (profileSex == normalized) return;
    profileSex = normalized;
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
    autoSyncNutritionToHealth = false;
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

    int exportedRuns = 0;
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
          ? await HealthSyncService.instance.hasPermissions(skipAvailabilityCheck: true)
          : await HealthSyncService.instance.requestPermissions(skipAvailabilityCheck: true);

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
      if (autoSyncRunsToHealth) {
        final bool canWrite = await HealthSyncService.instance
            .hasRunningWritePermissions(skipAvailabilityCheck: true);
        if (canWrite) {
          for (final run in runHistory) {
            if (run.id.startsWith('hc_run_') || _exportedRunIds.contains(run.id)) {
              continue;
            }
            if (run.durationSeconds < 20) continue;
            final ok = await HealthSyncService.instance
                .writeRunSessionToHealthConnect(run, skipPermissionCheck: true);
            if (ok) {
              _exportedRunIds.add(run.id);
              exportedRuns++;
            }
          }
        }
      }

      if (autoSyncNutritionToHealth) {
        await syncPendingNutritionToHealthConnect();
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
        skipAvailabilityCheck: true,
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
      if (kDebugMode) debugPrint('Health sync error: ${e.runtimeType}');
      healthSyncStatus = 'Health sync failed. Please try again.';
      if (exportedRuns > 0) {
        _markAllDirty();
        await _saveData();
      }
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
      final Set<String> existingRunIds = runHistory.map((e) => e.id).toSet();
      for (final r in unmatchedRuns) {
        if (!existingRunIds.add(r.id)) continue;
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
      final Set<String> existingSessionIds = sessionHistory.map((s) => s.id).toSet();
      for (final cand in unmatched) {
        if (!existingSessionIds.add(cand.id)) continue;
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
        _refreshEffectiveProfileImagePath();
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
    final String? oldAvatar = googleLocalAvatarPath;
    googleAccountName = null;
    googleAccountEmail = null;
    googleAccountPhotoUrl = null;
    if (profileImagePath != null && profileImagePath == oldAvatar) {
      profileImagePath = null;
    }
    googleLocalAvatarPath = null;
    if (oldAvatar != null && oldAvatar.trim().isNotEmpty) {
      try {
        final File avatarFile = File(oldAvatar);
        if (avatarFile.existsSync()) {
          await avatarFile.delete();
        }
      } catch (_) {}
    }
    _refreshEffectiveProfileImagePath();
    googleDriveStatus = 'Signed out of Google';
    _savePrefsOnly();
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
      final String encoded = await Isolate.run(() => jsonEncode(payload));
      final res = await GoogleDriveService.instance.uploadBackup(
        jsonPayload: encoded,
        customWebClientId: googleCustomWebClientId,
      );
      if (res.success) {
        lastDriveBackupTime = res.info?.modifiedTime ?? DateTime.now();
        googleDriveStatus = 'Backed up workouts, runs, nutrition & images to Drive';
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

      final String rawJson = res.payloadJson!;
      final dynamic decoded = await Isolate.run(() => jsonDecode(rawJson));
      if (decoded is! Map<String, dynamic>) {
        googleDriveStatus = 'Invalid Drive backup file format';
        return GoogleDriveOpResult(success: false, message: googleDriveStatus);
      }

      lastDriveBackupTime = res.info?.modifiedTime ?? DateTime.now();
      googleDriveStatus = 'Restored workouts, runs, nutrition & images from Drive';
      await restoreFullBackupPayload(decoded);
      return res;
    } catch (e) {
      if (kDebugMode) debugPrint('Drive restore failed: ${e.runtimeType}');
      googleDriveStatus = 'Restore failed. The backup file may be invalid.';
      return GoogleDriveOpResult(success: false, message: googleDriveStatus);
    } finally {
      isBackingUpToDrive = false;
      notifyListeners();
    }
  }

  // ─── EXPORT/IMPORT (LOSSLESS LOCAL + CLOUD SHARED PAYLOAD) ───

  Future<Map<String, dynamic>> buildFullBackupPayload({
    List<String>? overrideAllowedImageRoots,
  }) async {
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
      'calendarSortEnabled': calendarSortEnabled,
      'showCalendar': showCalendar,
      'showTimer': showTimer,
      'showQuote': showQuote,
      'customQuote': customQuote,
      'homeWidgetOrder': homeWidgetOrder,
      'navTabOrder': navTabOrder,
      'showRunningTab': showRunningTab,
      'showNutritionTab': showNutritionTab,
      'showMeasurementsTab': showMeasurementsTab,
      'showProgressTab': showProgressTab,
      'nutritionSettings': nutritionSettings.toJson(),
      'foodLogs': foodLogs.map((e) => e.toJson()).toList(),
      'customFoods': customFoods.map((f) => f.toJson()).toList(),
      'waterLogs': waterLogs,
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
      'autoSyncNutritionToHealth': autoSyncNutritionToHealth,
      if (lastHealthSyncTime != null)
        'lastHealthSyncTime': lastHealthSyncTime!.toIso8601String(),
      // Intentionally omit active OAuth identity and Carto API key from unencrypted backups.
    };

    List<String>? allowedRoots = overrideAllowedImageRoots;
    Future<List<String>> getAllowedRoots() async {
      if (allowedRoots != null) return allowedRoots!;
      final roots = <String>[];
      try {
        roots.add((await getApplicationDocumentsDirectory()).path);
      } catch (_) {}
      try {
        roots.add((await getApplicationCacheDirectory()).path);
      } catch (_) {}
      try {
        roots.add((await getTemporaryDirectory()).path);
      } catch (_) {}
      allowedRoots = roots;
      return roots;
    }

    Future<bool> isAllowedImageFile(String path, List<int> bytes) async {
      if (bytes.length > _maxBackupImageBytes || !_looksLikeImageBytes(bytes)) {
        return false;
      }
      final roots = await getAllowedRoots();
      return roots.any((root) => _isPathInsideDir(path, root));
    }

    final String? avatarPath = effectiveProfileImagePath;
    if (avatarPath != null && File(avatarPath).existsSync()) {
      final bytes = await File(avatarPath).readAsBytes();
      if (await isAllowedImageFile(avatarPath, bytes)) {
        backup['profileImageBase64'] = base64Encode(bytes);
      }
    }

    final List<Map<String, dynamic>> daysBackup = <Map<String, dynamic>>[];
    for (final day in days) {
      final dayJson = day.toJson();
      dayJson.remove('imagePath');
      if (day.imagePath != null && File(day.imagePath!).existsSync()) {
        final bytes = await File(day.imagePath!).readAsBytes();
        if (await isAllowedImageFile(day.imagePath!, bytes)) {
          dayJson['imageBase64'] = base64Encode(bytes);
        }
      }
      daysBackup.add(dayJson);
    }
    backup['days'] = daysBackup;
    return backup;
  }

  Future<bool> restoreFullBackupPayload(
    Map<String, dynamic> backup, {
    String? overrideDocumentsDir,
    bool persist = true,
  }) async {
    final String docsPath =
        overrideDocumentsDir ?? (await getApplicationDocumentsDirectory()).path;

    // Parse & validate everything into local variables before mutating live state.
    final String nextUserName = backup['userName']?.toString() ?? 'My Name';
    final bool nextIsDarkMode = backup['isDarkMode'] is bool ? backup['isDarkMode'] as bool : true;
    final bool nextIsKg = backup['isKg'] is bool ? backup['isKg'] as bool : false;
    final bool nextIsFirstLaunch =
        backup['isFirstLaunch'] is bool ? backup['isFirstLaunch'] as bool : false;
    final bool nextUseMaterialYou =
        backup['useMaterialYou'] is bool ? backup['useMaterialYou'] as bool : false;

    final bool nextCalendarSortEnabled = backup['calendarSortEnabled'] is bool
        ? backup['calendarSortEnabled'] as bool
        : true;
    final bool nextShowCalendar =
        backup['showCalendar'] is bool ? backup['showCalendar'] as bool : true;
    final bool nextShowTimer =
        backup['showTimer'] is bool ? backup['showTimer'] as bool : true;
    final bool nextShowQuote =
        backup['showQuote'] is bool ? backup['showQuote'] as bool : false;
    final String nextCustomQuote =
        backup['customQuote']?.toString() ?? 'Push harder than yesterday.';
    final List<String> nextHomeWidgetOrder = backup['homeWidgetOrder'] is List
        ? (backup['homeWidgetOrder'] as List)
            .map((e) => e.toString())
            .where((s) => s == 'calendar' || s == 'timer' || s == 'quote')
            .take(3)
            .toList()
        : ['calendar', 'timer', 'quote'];
    final List<String> nextNavTabOrder = backup['navTabOrder'] is List
        ? normalizeNavTabOrder(
            (backup['navTabOrder'] as List).map((e) => e.toString()),
          )
        : List<String>.from(defaultNavTabOrder);
    final bool nextShowRunningTab =
        backup['showRunningTab'] is bool ? backup['showRunningTab'] as bool : true;
    final bool nextShowNutritionTab =
        backup['showNutritionTab'] is bool ? backup['showNutritionTab'] as bool : true;
    final bool nextShowMeasurementsTab = backup['showMeasurementsTab'] is bool
        ? backup['showMeasurementsTab'] as bool
        : true;
    final bool nextShowProgressTab =
        backup['showProgressTab'] is bool ? backup['showProgressTab'] as bool : true;
    final NutritionSettings? nextNutritionSettings =
        backup['nutritionSettings'] is Map
            ? NutritionSettings.fromJson(
                Map<String, dynamic>.from(backup['nutritionSettings'] as Map),
              )
            : null;
    final List<FoodLogEntry>? nextFoodLogs = backup['foodLogs'] is List
        ? (backup['foodLogs'] as List)
            .take(_maxFoodLogs)
            .whereType<Map>()
            .map((e) => FoodLogEntry.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : null;
    final List<FoodItem>? nextCustomFoods = backup['customFoods'] is List
        ? (backup['customFoods'] as List)
            .take(_maxCustomFoods)
            .whereType<Map>()
            .map((f) => FoodItem.fromJson(Map<String, dynamic>.from(f)))
            .toList()
        : null;
    Map<String, int>? nextWaterLogs;
    if (backup['waterLogs'] is Map) {
      final rawWater = Map<String, dynamic>.from(backup['waterLogs'] as Map);
      nextWaterLogs = {};
      for (final entry in rawWater.entries.take(_maxWaterLogDays)) {
        if (parseGymDateKey(entry.key) == null) continue;
        final val = entry.value;
        if (val is num && val.isFinite) {
          final int ml = val.toInt().clamp(0, 20000);
          if (ml > 0) nextWaterLogs[entry.key] = ml;
        }
      }
    }

    final String nextThemePresetId =
        backup['themePresetId'] is String ? backup['themePresetId'] as String : 'default_black';
    final String? nextAppIconId = backup['appIconId'] is String
        ? AppIconService.normalizeIconId(backup['appIconId'] as String)
        : null;
    final bool nextFrostedBlurEnabled = backup['frostedBlurEnabled'] is bool
        ? backup['frostedBlurEnabled'] as bool
        : frostedBlurEnabled;
    final double nextBlurIntensity =
        (backup['blurIntensity'] is num && (backup['blurIntensity'] as num).isFinite)
            ? (backup['blurIntensity'] as num).toDouble().clamp(0.15, 1.0)
            : blurIntensity;
    final Color nextCustomThemeColor =
        (backup['customThemeColor'] is num && (backup['customThemeColor'] as num).isFinite)
            ? Color((backup['customThemeColor'] as num).toInt())
            : _customThemeColor;
    final List<int> nextCustomColorHistory = backup['customColorHistory'] is List
        ? (backup['customColorHistory'] as List)
            .whereType<num>()
            .where((e) => e.isFinite)
            .take(8)
            .map((e) => e.toInt())
            .toList()
        : _customColorHistory;
    final int nextLiveIndicatorColorValue =
        (backup['liveIndicatorColorValue'] is num &&
                (backup['liveIndicatorColorValue'] as num).isFinite)
            ? (backup['liveIndicatorColorValue'] as num).toInt()
            : _liveIndicatorColorValue;

    Map<String, List<WeightRecord>>? nextExerciseProgress;
    if (backup['exerciseProgress'] is Map) {
      final Map<String, dynamic> epMap =
          Map<String, dynamic>.from(backup['exerciseProgress'] as Map);
      nextExerciseProgress = {};
      for (final entry in epMap.entries.take(_maxBackupDays)) {
        if (entry.value is! List) continue;
        nextExerciseProgress[entry.key] = (entry.value as List)
            .whereType<Map>()
            .take(_maxBackupListItems)
            .map((e) => WeightRecord.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
    }

    List<WorkoutSession>? nextSessionHistory;
    if (backup['sessionHistory'] is List) {
      nextSessionHistory = (backup['sessionHistory'] as List)
          .whereType<Map>()
          .take(_maxBackupListItems)
          .map((s) => WorkoutSession.fromJson(Map<String, dynamic>.from(s)))
          .toList();
    }
    WorkoutSession? nextActiveSession = backup['activeSession'] is Map
        ? WorkoutSession.fromJson(Map<String, dynamic>.from(backup['activeSession'] as Map))
        : activeSession;

    Set<String>? nextGymDays;
    if (backup['gymDays'] is List) {
      nextGymDays = (backup['gymDays'] as List)
          .take(_maxBackupListItems)
          .map((e) => e.toString())
          .where((s) => parseGymDateKey(s) != null)
          .toSet();
    }
    final int nextGymDayColorValue =
        (backup['gymDayColorValue'] is num && (backup['gymDayColorValue'] as num).isFinite)
            ? (backup['gymDayColorValue'] as num).toInt()
            : gymDayColorValue;

    List<MeasurementCategory>? nextMeasurementCategories;
    if (backup['measurementCategories'] is List) {
      nextMeasurementCategories = (backup['measurementCategories'] as List)
          .whereType<Map>()
          .take(200)
          .map((c) => MeasurementCategory.fromJson(Map<String, dynamic>.from(c)))
          .toList();
    }
    Map<String, List<MeasurementRecord>>? nextMeasurementHistory;
    if (backup['measurementHistory'] is Map) {
      final Map<String, dynamic> mhMap =
          Map<String, dynamic>.from(backup['measurementHistory'] as Map);
      nextMeasurementHistory = {};
      for (final entry in mhMap.entries.take(200)) {
        if (entry.value is! List) continue;
        nextMeasurementHistory[entry.key] = (entry.value as List)
            .whereType<Map>()
            .take(_maxBackupListItems)
            .map((r) => MeasurementRecord.fromJson(Map<String, dynamic>.from(r)))
            .toList();
      }
    }
    final int nextReminderDays =
        (backup['measurementReminderDays'] is num &&
                (backup['measurementReminderDays'] as num).isFinite)
            ? (backup['measurementReminderDays'] as num).toInt().clamp(1, 365)
            : measurementReminderDays;
    final DateTime? nextLastMeasurementDate = backup['lastMeasurementDate'] != null
        ? DateTime.tryParse(backup['lastMeasurementDate'].toString())
        : lastMeasurementDate;

    List<RunSession>? nextRunHistory;
    if (backup['runHistory'] is List) {
      nextRunHistory = (backup['runHistory'] as List)
          .whereType<Map>()
          .take(_maxBackupListItems)
          .map((r) => RunSession.fromJson(Map<String, dynamic>.from(r)))
          .toList();
    }

    final bool nextRunUseMiles =
        backup['runUseMiles'] is bool ? backup['runUseMiles'] as bool : runUseMiles;
    final bool nextRunMapConsent = backup['runMapConsentAccepted'] is bool
        ? backup['runMapConsentAccepted'] as bool
        : runMapConsentAccepted;
    final bool nextRunMapEnabled =
        backup['runMapEnabled'] is bool ? backup['runMapEnabled'] as bool : runMapEnabled;
    final bool nextRunLocationEnabled = backup['runLocationEnabled'] is bool
        ? backup['runLocationEnabled'] as bool
        : runLocationEnabled;
    final String nextRunMapProvider =
        backup['runMapProvider'] is String ? backup['runMapProvider'] as String : runMapProvider;
    final String nextRunMapColorId =
        backup['runMapColorId'] is String ? backup['runMapColorId'] as String : runMapColorId;
    final int nextRunMapCustomColorValue =
        (backup['runMapCustomColorValue'] is num &&
                (backup['runMapCustomColorValue'] as num).isFinite)
            ? (backup['runMapCustomColorValue'] as num).toInt()
            : runMapCustomColorValue;
    final double nextRunTargetDistanceKm =
        (backup['runTargetDistanceKm'] is num &&
                (backup['runTargetDistanceKm'] as num).isFinite)
            ? (backup['runTargetDistanceKm'] as num).toDouble().clamp(0.0, 200.0)
            : runTargetDistanceKm;
    final double? nextProfileWeightKg =
        (backup['profileWeightKg'] is num && (backup['profileWeightKg'] as num).isFinite)
            ? (backup['profileWeightKg'] as num).toDouble().clamp(25.0, 250.0)
            : profileWeightKg;
    final double? nextProfileHeightCm =
        (backup['profileHeightCm'] is num && (backup['profileHeightCm'] as num).isFinite)
            ? (backup['profileHeightCm'] as num).toDouble().clamp(100.0, 250.0)
            : profileHeightCm;
    final int? nextProfileAge =
        (backup['profileAge'] is num && (backup['profileAge'] as num).isFinite)
            ? (backup['profileAge'] as num).toInt().clamp(10, 100)
            : profileAge;
    final String nextProfileSex =
        backup['profileSex'] is String ? backup['profileSex'] as String : profileSex;
    final bool nextHealthConnectEnabled = backup['healthConnectEnabled'] is bool
        ? backup['healthConnectEnabled'] as bool
        : healthConnectEnabled;
    final bool nextAutoSyncRunsToHealth = backup['autoSyncRunsToHealth'] is bool
        ? backup['autoSyncRunsToHealth'] as bool
        : autoSyncRunsToHealth;
    final bool nextAutoSyncNutritionToHealth =
        backup['autoSyncNutritionToHealth'] is bool
            ? backup['autoSyncNutritionToHealth'] as bool
            : autoSyncNutritionToHealth;
    final DateTime? nextLastHealthSyncTime = backup['lastHealthSyncTime'] != null
        ? DateTime.tryParse(backup['lastHealthSyncTime'].toString())
        : lastHealthSyncTime;

    final int ts = DateTime.now().millisecondsSinceEpoch;
    final String? oldProfileImagePath = profileImagePath;
    String? nextProfileImagePath = profileImagePath;
    if (backup['profileImageBase64'] is String &&
        (backup['profileImageBase64'] as String).isNotEmpty) {
      final String profileB64 = backup['profileImageBase64'] as String;
      final Uint8List decodedBytes =
          await Isolate.run(() => base64Decode(profileB64));
      if (decodedBytes.length <= _maxBackupImageBytes &&
          _looksLikeImageBytes(decodedBytes)) {
        final File imgFile = File('$docsPath/profile_$ts.jpg');
        await imgFile.writeAsBytes(decodedBytes, flush: true);
        nextProfileImagePath = imgFile.path;
      }
    }

    final Set<String> oldDayImages = days
        .map((d) => d.imagePath)
        .whereType<String>()
        .toSet();
    List<WorkoutDay>? nextDays;
    if (backup['days'] is List) {
      final List<WorkoutDay> importedDays = <WorkoutDay>[];
      int daySeq = 0;
      for (final raw in (backup['days'] as List).take(_maxBackupDays)) {
        if (raw is! Map) continue;
        final Map<String, dynamic> d = Map<String, dynamic>.from(raw);
        // Never trust arbitrary file paths from backup JSON (prevents local file read/exfiltration).
        d.remove('imagePath');
        if (d['imageBase64'] is String &&
            (d['imageBase64'] as String).isNotEmpty) {
          final String b64 = d['imageBase64'] as String;
          final Uint8List decodedBytes = await Isolate.run(() => base64Decode(b64));
          if (decodedBytes.length <= _maxBackupImageBytes &&
              _looksLikeImageBytes(decodedBytes)) {
            String safeId = (d['id']?.toString() ?? 'day_$daySeq')
                .replaceAll(_unsafeIdCharRe, '_');
            if (safeId.length > 64) safeId = safeId.substring(0, 64);
            final File imgFile = File('$docsPath/day_${safeId}_${ts}_$daySeq.jpg');
            await imgFile.writeAsBytes(decodedBytes, flush: true);
            d['imagePath'] = imgFile.path;
          }
        }
        importedDays.add(WorkoutDay.fromJson(d));
        daySeq++;
      }
      nextDays = importedDays;
    }

    // Commit atomically after all parsing & validation succeeded.
    userName = nextUserName;
    isDarkMode = nextIsDarkMode;
    isKg = nextIsKg;
    isFirstLaunch = nextIsFirstLaunch;
    _useMaterialYou = nextUseMaterialYou;
    calendarSortEnabled = nextCalendarSortEnabled;
    showCalendar = nextShowCalendar;
    showTimer = nextShowTimer;
    showQuote = nextShowQuote;
    customQuote = nextCustomQuote;
    homeWidgetOrder = nextHomeWidgetOrder.isNotEmpty
        ? nextHomeWidgetOrder
        : ['calendar', 'timer', 'quote'];
    navTabOrder = nextNavTabOrder;
    showRunningTab = nextShowRunningTab;
    showNutritionTab = nextShowNutritionTab;
    showMeasurementsTab = nextShowMeasurementsTab;
    showProgressTab = nextShowProgressTab;
    if (nextNutritionSettings != null) {
      nutritionSettings = nextNutritionSettings;
    }
    if (nextFoodLogs != null) {
      foodLogs = nextFoodLogs;
    }
    if (nextCustomFoods != null) {
      customFoods = nextCustomFoods;
    }
    if (nextWaterLogs != null) {
      waterLogs = nextWaterLogs;
    }
    _themePresetId = nextThemePresetId;
    if (nextAppIconId != null) {
      appIconId = nextAppIconId;
      unawaited(AppIconService.setAppIcon(appIconId));
    }
    frostedBlurEnabled = nextFrostedBlurEnabled;
    blurIntensity = nextBlurIntensity;
    _customThemeColor = nextCustomThemeColor;
    _customColorHistory = nextCustomColorHistory;
    _cachedCustomColorHistory = null;
    _liveIndicatorColorValue = nextLiveIndicatorColorValue;
    if (nextExerciseProgress != null) exerciseProgress = nextExerciseProgress;
    if (nextSessionHistory != null) sessionHistory = nextSessionHistory;
    activeSession = nextActiveSession;
    if (nextGymDays != null) gymDays = nextGymDays;
    gymDayColorValue = nextGymDayColorValue;
    if (nextMeasurementCategories != null) {
      measurementCategories = nextMeasurementCategories;
    }
    if (nextMeasurementHistory != null) {
      measurementHistory = nextMeasurementHistory;
    }
    measurementReminderDays = nextReminderDays;
    lastMeasurementDate = nextLastMeasurementDate;
    measurementRevision++;
    if (nextRunHistory != null) runHistory = nextRunHistory;
    runUseMiles = nextRunUseMiles;
    runMapConsentAccepted = nextRunMapConsent;
    runMapEnabled = nextRunMapEnabled;
    runLocationEnabled = nextRunLocationEnabled;
    runMapProvider = nextRunMapProvider;
    runMapColorId = nextRunMapColorId;
    runMapCustomColorValue = nextRunMapCustomColorValue;
    runTargetDistanceKm = nextRunTargetDistanceKm;
    profileWeightKg = nextProfileWeightKg;
    profileHeightCm = nextProfileHeightCm;
    profileAge = nextProfileAge;
    profileSex = nextProfileSex;
    healthConnectEnabled = nextHealthConnectEnabled;
    autoSyncRunsToHealth = nextAutoSyncRunsToHealth;
    autoSyncNutritionToHealth = nextAutoSyncNutritionToHealth;
    lastHealthSyncTime = nextLastHealthSyncTime;
    // Do NOT overwrite active Google Sign-In identity (email/name/photo) from untrusted backup.
    if (nextProfileImagePath != oldProfileImagePath &&
        oldProfileImagePath != null &&
        oldProfileImagePath != googleLocalAvatarPath &&
        _isPathInsideDir(oldProfileImagePath, docsPath)) {
      try {
        final f = File(oldProfileImagePath);
        if (f.existsSync()) unawaited(f.delete());
      } catch (_) {}
    }
    profileImagePath = nextProfileImagePath;
    if (nextDays != null) {
      final newImages = nextDays.map((d) => d.imagePath).whereType<String>().toSet();
      for (final oldPath in oldDayImages) {
        if (!newImages.contains(oldPath) && _isPathInsideDir(oldPath, docsPath)) {
          try {
            final f = File(oldPath);
            if (f.existsSync()) unawaited(f.delete());
          } catch (_) {}
        }
      }
      days = nextDays;
    }
    _refreshEffectiveProfileImagePath();
    _sortDays();
    _markAllDirty();
    if (persist) {
      await _saveData();
    }
    return true;
  }

  Future<void> exportData() async {
    try {
      final Map<String, dynamic> backup = await buildFullBackupPayload();
      final String backupData = await Isolate.run(() => jsonEncode(backup));

      try {
        final Uint8List fileBytes =
            await Isolate.run(() => Uint8List.fromList(utf8.encode(backupData)));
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
      } catch (_) {
        final directory = await getTemporaryDirectory();
        final file = File('${directory.path}/WorkoutBackup.json');
        await file.writeAsString(backupData);
        try {
          await SharePlus.instance.share(
            ShareParams(files: [XFile(file.path)], subject: 'My Workout Backup'),
          );
        } finally {
          try {
            if (file.existsSync()) await file.delete();
          } catch (_) {}
        }
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Error exporting data: ${e.runtimeType}');
    }
  }

  Future<void> importData() async {
    try {
      final FilePickerResult? result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['json'],
      );

      if (result != null && result.files.single.path != null) {
        final File file = File(result.files.single.path!);
        final int size = await file.length();
        if (size <= 0 || size > _maxBackupFileBytes) {
          return;
        }
        final String content = await file.readAsString();
        final dynamic decoded = await Isolate.run(() => jsonDecode(content));
        if (decoded is! Map) return;
        final Map<String, dynamic> backup = Map<String, dynamic>.from(decoded);
        await restoreFullBackupPayload(backup);
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Error importing data: ${e.runtimeType}');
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

  Future<void> _saveData({bool notify = true}) {
    if (notify) notifyListeners();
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
      final bool writePrefs = _dirtyPrefs;
      final bool writeDays = _dirtyDays;
      final bool writeProgress = _dirtyProgress;
      final bool writeSessions = _dirtySessions;
      final bool writeMeasurements = _dirtyMeasurements;
      final bool writeRuns = _dirtyRuns;
      final bool writeNutrition = _dirtyNutrition;
      final bool writeWidgets = _dirtyWidgets;
      _dirtyPrefs = false;
      _dirtyDays = false;
      _dirtyProgress = false;
      _dirtySessions = false;
      _dirtyMeasurements = false;
      _dirtyRuns = false;
      _dirtyNutrition = false;
      _dirtyWidgets = false;
      // Default to full persist if called via unmarked _saveData().
      final bool anyMarked = writePrefs ||
          writeDays ||
          writeProgress ||
          writeSessions ||
          writeMeasurements ||
          writeRuns ||
          writeNutrition ||
          writeWidgets;
      final bool fullData = !anyMarked ||
          writeDays ||
          writeProgress ||
          writeSessions ||
          writeMeasurements ||
          writeRuns;
      await _persistPrefsImpl(
        prefsOnly: !fullData,
        includeNutrition: !anyMarked || writeNutrition,
        updateWidgets: !anyMarked ||
            writeWidgets ||
            writeDays ||
            writeSessions,
      );
    } while (_saveRequestedAgain);
  }

  Future<void> _persistPrefsImpl({
    bool prefsOnly = false,
    bool includeNutrition = true,
    bool updateWidgets = true,
  }) async {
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

    await prefs.setBool('calendar_sort_enabled', calendarSortEnabled);
    await prefs.setBool('show_calendar', showCalendar);
    await prefs.setBool('show_timer', showTimer);
    await prefs.setBool('show_quote', showQuote);
    await prefs.setString('custom_quote', customQuote);
    await prefs.setStringList('home_widget_order', homeWidgetOrder);
    await prefs.setStringList('nav_tab_order', navTabOrder);
    await prefs.setBool('show_running_tab', showRunningTab);
    await prefs.setBool('show_nutrition_tab', showNutritionTab);
    await prefs.setBool('show_measurements_tab', showMeasurementsTab);
    await prefs.setBool('show_progress_tab', showProgressTab);
    if (includeNutrition) {
      await prefs.setString(
        'nutrition_settings',
        jsonEncode(nutritionSettings.toJson()),
      );
      await prefs.setString(
        'food_logs',
        jsonEncode(foodLogs.map((e) => e.toJson()).toList()),
      );
      await prefs.setString(
        'custom_foods',
        jsonEncode(customFoods.map((f) => f.toJson()).toList()),
      );
      await prefs.setString(
        'water_logs',
        jsonEncode(waterLogs),
      );
    }
    await prefs.setBool('ai_agent_enabled', aiAgentEnabled);
    await prefs.setBool('ai_consent_accepted', aiConsentAccepted);
    await prefs.setBool('has_seen_flex_intro', hasSeenFlexIntro);
    await prefs.setString('gemini_api_key', geminiApiKey);
    await prefs.setString('openai_api_key', openaiApiKey);
    await prefs.setString('claude_api_key', claudeApiKey);
    await prefs.setString('deepseek_api_key', deepseekApiKey);
    await prefs.setString('gemini_model', geminiModel);

    if (profileImagePath != null) {
      await prefs.setString('profile_image', profileImagePath!);
    } else {
      await prefs.remove('profile_image');
    }

    await prefs.setInt('gym_day_color', gymDayColorValue);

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

    if (!prefsOnly) {
      List<String> jsonList = days.map((d) => jsonEncode(d.toJson())).toList();
      await prefs.setStringList('workout_days', jsonList);

      await prefs.setString(
        'exercise_progress',
        jsonEncode(exerciseProgress.map((k, v) => MapEntry(k, v.map((e) => e.toJson()).toList()))),
      );

      // Save session tracking
      await prefs.setString(
        'session_history',
        jsonEncode(sessionHistory.map((s) => s.toJson()).toList()),
      );
      if (activeSession != null) {
        await prefs.setString('active_session', jsonEncode(activeSession!.toJson()));
      } else {
        await prefs.remove('active_session');
      }

      // Save gym attendance days
      final List<String> sortedGymDays = gymDays.toList()..sort();
      await prefs.setStringList('gym_days', sortedGymDays);

      // Save body measurements
      await prefs.setString(
        'measurement_categories',
        jsonEncode(measurementCategories.map((c) => c.toJson()).toList()),
      );
      await prefs.setString(
        'measurement_history',
        jsonEncode(measurementHistory.map((k, v) => MapEntry(k, v.map((r) => r.toJson()).toList()))),
      );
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
      await prefs.setBool('auto_sync_nutrition_to_health', autoSyncNutritionToHealth);
      await prefs.setStringList('exported_hc_run_ids', _exportedRunIds.toList());
      await prefs.setStringList(
        'exported_hc_food_ids',
        _exportedFoodLogIds.toList(),
      );
      if (lastHealthSyncTime != null) {
        await prefs.setString('last_health_sync_time', lastHealthSyncTime!.toIso8601String());
      } else {
        await prefs.remove('last_health_sync_time');
      }
      if (lastDriveBackupTime != null) {
        await prefs.setString('last_drive_backup_time', lastDriveBackupTime!.toIso8601String());
      } else {
        await prefs.remove('last_drive_backup_time');
      }
    }

    if (updateWidgets) {
      HomeWidgetService.updateAllWidgets(this);
    }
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
    
    calendarSortEnabled = prefs.getBool('calendar_sort_enabled') ?? true;
    showCalendar = prefs.getBool('show_calendar') ?? true;
    showTimer = prefs.getBool('show_timer') ?? true;
    showQuote = prefs.getBool('show_quote') ?? false; // THE FIX: Default Off
    customQuote = prefs.getString('custom_quote') ?? "Push harder than yesterday.";
    homeWidgetOrder = prefs.getStringList('home_widget_order') ?? ['calendar', 'timer', 'quote']; // THE FIX: Order
    navTabOrder = normalizeNavTabOrder(
      prefs.getStringList('nav_tab_order') ?? defaultNavTabOrder,
    );
    showRunningTab = prefs.getBool('show_running_tab') ?? true;
    showNutritionTab = prefs.getBool('show_nutrition_tab') ?? true;
    showMeasurementsTab = prefs.getBool('show_measurements_tab') ?? true;
    showProgressTab = prefs.getBool('show_progress_tab') ?? true;
    final String? nutritionSettingsJson = prefs.getString('nutrition_settings');
    if (nutritionSettingsJson != null) {
      try {
        nutritionSettings = NutritionSettings.fromJson(
          Map<String, dynamic>.from(jsonDecode(nutritionSettingsJson) as Map),
        );
      } catch (_) {}
    }
    final String? foodLogsJson = prefs.getString('food_logs');
    if (foodLogsJson != null) {
      try {
        final List<dynamic> decoded = jsonDecode(foodLogsJson) as List<dynamic>;
        foodLogs = decoded
            .take(_maxFoodLogs)
            .whereType<Map>()
            .map((e) => FoodLogEntry.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      } catch (_) {}
    }
    final String? customFoodsJson = prefs.getString('custom_foods');
    if (customFoodsJson != null) {
      try {
        final List<dynamic> decoded = jsonDecode(customFoodsJson) as List<dynamic>;
        customFoods = decoded
            .take(_maxCustomFoods)
            .whereType<Map>()
            .map((f) => FoodItem.fromJson(Map<String, dynamic>.from(f)))
            .toList();
      } catch (_) {}
    }
    final String? waterLogsJson = prefs.getString('water_logs');
    if (waterLogsJson != null) {
      try {
        final Map<String, dynamic> decoded =
            Map<String, dynamic>.from(jsonDecode(waterLogsJson) as Map);
        final Map<String, int> parsed = {};
        for (final entry in decoded.entries.take(_maxWaterLogDays)) {
          if (parseGymDateKey(entry.key) == null) continue;
          final val = entry.value;
          if (val is num && val.isFinite) {
            final int ml = val.toInt().clamp(0, 20000);
            if (ml > 0) parsed[entry.key] = ml;
          }
        }
        waterLogs = parsed;
      } catch (_) {}
    }
    aiAgentEnabled = prefs.getBool('ai_agent_enabled') ?? false;
    aiConsentAccepted = prefs.getBool('ai_consent_accepted') ?? false;
    hasSeenFlexIntro = prefs.getBool('has_seen_flex_intro') ?? false;
    geminiApiKey = prefs.getString('gemini_api_key') ?? '';
    openaiApiKey = prefs.getString('openai_api_key') ?? '';
    claudeApiKey = prefs.getString('claude_api_key') ?? '';
    deepseekApiKey = prefs.getString('deepseek_api_key') ?? '';
    geminiModel = prefs.getString('gemini_model') ?? 'gemini-3.8-flash';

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
      lastMeasurementDate = DateTime.tryParse(lastMeasDate);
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
    autoSyncNutritionToHealth =
        prefs.getBool('auto_sync_nutrition_to_health') ?? false;
    _exportedRunIds = (prefs.getStringList('exported_hc_run_ids') ?? []).toSet();
    _exportedFoodLogIds =
        (prefs.getStringList('exported_hc_food_ids') ?? []).toSet();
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
    _cachedCustomColorHistory = null;
    _refreshEffectiveProfileImagePath();

    notifyListeners();

    // Sync data to Android home screen widgets on load
    HomeWidgetService.updateAllWidgets(this);
  }

  @override
  void dispose() {
    _debounceSaveTimer?.cancel();
    _debounceSaveTimer = null;
    _autoHealthSyncTimer?.cancel();
    _autoHealthSyncTimer = null;
    HomeWidgetService.cancelPending();
    super.dispose();
  }
}
