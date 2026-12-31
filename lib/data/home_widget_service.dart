import 'dart:async';
import 'dart:convert';
import 'package:home_widget/home_widget.dart';
import '../state/workout_state.dart';

/// Service that syncs workout data from [WorkoutState] to native Android
/// home-screen widgets via the `home_widget` package.
///
/// Performance & RAM Optimization:
/// - Event-driven updates only (no periodic background wake-ups).
/// - Debounces rapid consecutive calls to avoid IPC overhead and memory churn.
/// - Caches last-sent signatures to skip redundant native Glance re-renders.
class HomeWidgetService {
  static const String _androidTodayWidget = 'TodayWorkoutWidgetReceiver';
  static const String _androidStatsWidget = 'WeeklyStatsWidgetReceiver';

  static Timer? _debounceTimer;
  static const Duration _debounceDuration = Duration(milliseconds: 350);

  // Cached signatures to prevent redundant native re-renders
  static String? _lastTodaySignature;
  static String? _lastStatsSignature;

  /// Cancels any queued debounced update so disposed states are never retained.
  static void cancelPending() {
    _debounceTimer?.cancel();
    _debounceTimer = null;
  }

  /// Debounced sync for all widgets. Coalesces rapid state modifications
  /// (e.g. multiple checkbox toggles, typing, or saves) into a single batch update.
  static void updateAllWidgets(WorkoutState state) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(_debounceDuration, () {
      updateAllWidgetsNow(state);
    });
  }

  /// Immediately syncs and updates widgets if data has changed.
  static Future<void> updateAllWidgetsNow(WorkoutState state) async {
    _debounceTimer?.cancel();
    await Future.wait([
      updateTodayWidget(state),
      updateStatsWidget(state),
    ]);
  }

  /// Refreshes the today-workout widget only if data actually changed.
  static Future<void> updateTodayWidget(WorkoutState state) async {
    try {
      final changed = await _updateTodayWorkoutData(state);
      if (changed) {
        await HomeWidget.updateWidget(androidName: _androidTodayWidget);
      }
    } catch (_) {
      // Silently catch to prevent widget syncing from impacting main thread
    }
  }

  /// Refreshes the stats widget only if data actually changed.
  static Future<void> updateStatsWidget(WorkoutState state) async {
    try {
      final changed = await _updateWeeklyStatsData(state);
      if (changed) {
        await HomeWidget.updateWidget(androidName: _androidStatsWidget);
      }
    } catch (_) {
      // Silently catch to prevent widget syncing from impacting main thread
    }
  }

  // ─── PRIVATE HELPERS ────────────────────────────────────────

  static Future<bool> _updateTodayWorkoutData(WorkoutState state) async {
    final todaysWorkouts = state.getTodaysWorkouts();

    // Build pipe-delimited strings so Glance can parse them easily
    final names = <String>[];
    final progress = <String>[];
    final totals = <String>[];
    final completed = <String>[];

    for (final day in todaysWorkouts) {
      names.add(day.name);
      final exerciseItems = day.workouts.where((w) => !w.isDivider).toList();
      final total = exerciseItems.length;
      final done = exerciseItems.where((w) => w.isCompleted).length;
      totals.add(total.toString());
      completed.add(done.toString());
      progress.add(total > 0 ? (done / total * 100).round().toString() : '0');
    }

    final session = state.activeSession;
    final namesStr = names.join('|');
    final progressStr = progress.join('|');
    final totalsStr = totals.join('|');
    final completedStr = completed.join('|');
    final isActive = session != null;
    final sessionName = session?.dayName ?? '';
    final String sessionDuration = session?.durationFormatted ?? '';
    final int sessionElapsedMinutes = session?.duration.inMinutes ?? 0;
    final userName = state.userName;

    // Exclude seconds from signature to avoid 8 IPC writes + Glance renders every second.
    final signature = jsonEncode([
      names,
      progress,
      totals,
      completed,
      isActive,
      sessionName,
      sessionElapsedMinutes,
      userName,
    ]);
    if (_lastTodaySignature == signature) {
      return false; // No change: skip SharedPreferences writes and native re-render
    }
    _lastTodaySignature = signature;

    await HomeWidget.saveWidgetData<String>('today_workout_names', namesStr);
    await HomeWidget.saveWidgetData<String>('today_workout_progress', progressStr);
    await HomeWidget.saveWidgetData<String>('today_total_exercises', totalsStr);
    await HomeWidget.saveWidgetData<String>('today_completed_exercises', completedStr);
    await HomeWidget.saveWidgetData<bool>('is_active_session', isActive);
    await HomeWidget.saveWidgetData<String>('active_session_name', sessionName);
    await HomeWidget.saveWidgetData<String>('active_session_duration', sessionDuration);
    await HomeWidget.saveWidgetData<String>('widget_user_name', userName);

    return true;
  }

  static Future<bool> _updateWeeklyStatsData(WorkoutState state) async {
    final weeklyCount = state.getWeeklySessionCount();
    final monthlyCount = state.getMonthlySessionCount();
    final totalSessions = state.totalSessions;
    final avgDuration = state.getAverageSessionDuration().round();
    final totalDays = state.days.length;

    int totalExercises = 0;
    for (final day in state.days) {
      totalExercises += day.workouts.where((w) => !w.isDivider).length;
    }
    final streak = _calculateStreak(state);

    final signature = jsonEncode([
      weeklyCount,
      monthlyCount,
      totalSessions,
      avgDuration,
      totalDays,
      totalExercises,
      streak,
    ]);
    if (_lastStatsSignature == signature) {
      return false; // No change: skip SharedPreferences writes and native re-render
    }
    _lastStatsSignature = signature;

    await HomeWidget.saveWidgetData<int>('weekly_session_count', weeklyCount);
    await HomeWidget.saveWidgetData<int>('monthly_session_count', monthlyCount);
    await HomeWidget.saveWidgetData<int>('total_sessions', totalSessions);
    await HomeWidget.saveWidgetData<int>('avg_session_duration', avgDuration);
    await HomeWidget.saveWidgetData<int>('total_workout_days', totalDays);
    await HomeWidget.saveWidgetData<int>('total_exercises', totalExercises);
    await HomeWidget.saveWidgetData<int>('current_streak', streak);

    return true;
  }

  /// Calculates consecutive workout-day streak ending at today.
  static int _calculateStreak(WorkoutState state) {
    if (state.sessionHistory.isEmpty) return 0;

    // Gather unique workout dates (date-only)
    final workoutDates = <DateTime>{};
    for (final session in state.sessionHistory) {
      if (session.endTime != null) {
        final d = session.startTime;
        workoutDates.add(DateTime(d.year, d.month, d.day));
      }
    }
    if (workoutDates.isEmpty) return 0;

    final sorted = workoutDates.toList()..sort((a, b) => b.compareTo(a));
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);

    // Streak must include today or yesterday to be "current"
    if (sorted.first != todayDate &&
        sorted.first != todayDate.subtract(const Duration(days: 1))) {
      return 0;
    }

    int streak = 1;
    for (int i = 0; i < sorted.length - 1; i++) {
      final diff = sorted[i].difference(sorted[i + 1]).inDays;
      if (diff == 1) {
        streak++;
      } else {
        break;
      }
    }
    return streak;
  }
}
