import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/health_sync_service.dart';
import '../state/workout_state.dart';
import '../widgets/animated_entrance.dart';
import '../widgets/anchored_popup.dart';
import '../widgets/bouncing_widget.dart';
import '../widgets/frosted_surface.dart';
import '../widgets/health_heart_icon.dart';
import '../widgets/live_pulse_dot.dart';
import '../widgets/service_connected_sheet.dart';

class GoogleHealthPage extends StatefulWidget {
  final WorkoutState appState;

  const GoogleHealthPage({super.key, required this.appState});

  @override
  State<GoogleHealthPage> createState() => _GoogleHealthPageState();
}

class _GoogleHealthPageState extends State<GoogleHealthPage> {
  HealthIntegrationAvailability _availability =
      HealthIntegrationAvailability.unavailable;
  bool _hasPermissions = false;
  bool _importWatchWorkouts = false;
  bool _checking = true;
  int _refreshSpinTurns = 0;
  Timer? _refreshDebounce;

  @override
  void initState() {
    super.initState();
    // Defer Health Connect binder queries slightly so page push transition stays at 60/120fps.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _refreshDebounce = Timer(const Duration(milliseconds: 180), () {
        if (mounted) _refreshStatus();
      });
    });
  }

  @override
  void dispose() {
    _refreshDebounce?.cancel();
    super.dispose();
  }

  Future<void> _refreshStatus({bool spinIcon = false}) async {
    if (spinIcon && mounted) {
      setState(() => _refreshSpinTurns++);
    }
    final availability = await widget.appState.checkGoogleHealthAvailability();
    final bool hasPerm = availability == HealthIntegrationAvailability.available
        ? await widget.appState.hasGoogleHealthPermissions()
        : false;
    await widget.appState.verifyGoogleHealthConnectivity();
    if (!mounted) return;
    setState(() {
      _availability = availability;
      _hasPermissions = hasPerm;
      _checking = false;
    });
    if (hasPerm &&
        widget.appState.healthConnectEnabled &&
        widget.appState.todayHealthOverview == null) {
      await widget.appState.syncHealthData(
        silentOnly: true,
        importWatchRuns: true,
      );
    }
  }

  Future<void> _handlePrimaryAction() async {
    HapticFeedback.mediumImpact();
    if (_availability ==
        HealthIntegrationAvailability.needsHealthConnectInstall) {
      await HealthSyncService.instance.installHealthConnect();
      return;
    }
    if (_availability != HealthIntegrationAvailability.available) {
      await _refreshStatus();
      return;
    }
    if (!_hasPermissions || !widget.appState.healthConnectEnabled) {
      final bool ok = await widget.appState.connectGoogleHealth(
        requestRunWrite: widget.appState.autoSyncRunsToHealth,
      );
      if (!mounted) return;
      await _refreshStatus();
      if (!mounted) return;
      if (ok) {
        await showServiceConnectedSheet(
          context: context,
          service: ConnectedServiceType.googleHealth,
          isDark: widget.appState.isDarkMode,
          isPremiumBlack: !widget.appState.useMaterialYou &&
              widget.appState.themePresetId == 'default_black',
          accentColor: Theme.of(context).colorScheme.primary,
        );
        if (!mounted) return;
        await widget.appState.syncHealthData(
          importUnmatchedWorkouts: _importWatchWorkouts,
          importWatchRuns: true,
          syncBodyMetrics: true,
        );
      }
      return;
    }

    await widget.appState.syncHealthData(
      importUnmatchedWorkouts: _importWatchWorkouts,
      importWatchRuns: true,
      syncBodyMetrics: true,
    );
    await _refreshStatus();
  }

  void _showSwitchAccountDialog(
    BuildContext context,
    Color dialogBg,
    Color textColor,
    Color subTextColor,
    Color primaryColor,
    Color invertedColor, {
    BuildContext? anchorContext,
  }) {
    showAnchoredGeneralDialog(
      context: context,
      anchorContext: anchorContext,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: dialogBg,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: PopupStaggerItem(
          index: 0,
          child: Row(
            children: [
              HealthHeartIcon(size: 22, color: textColor),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Account & Connection',
                  style: TextStyle(color: textColor, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
        content: PopupStaggerItem(
          index: 1,
          child: Text(
            'Disconnect & sign out to switch to a different Google account in Health Connect, then tap Connect when ready.',
            style: TextStyle(color: subTextColor, fontSize: 13.5, height: 1.4),
          ),
        ),
        actions: [
          BouncingWidget(
            onTap: () => Navigator.pop(dialogCtx),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Text('Cancel', style: TextStyle(color: subTextColor)),
            ),
          ),
          BouncingWidget(
            onTap: () async {
              Navigator.pop(dialogCtx);
              await widget.appState.disconnectGoogleHealth(revokePermissions: true);
              await _refreshStatus();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Text(
                'Disconnect',
                style: TextStyle(color: textColor, fontWeight: FontWeight.w600),
              ),
            ),
          ),
          BouncingWidget(
            onTap: () async {
              Navigator.pop(dialogCtx);
              await widget.appState.signOutAndSwitchHealthAccount(
                openSystemHealthSettings: true,
              );
              await _refreshStatus();
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: primaryColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Sign Out & Switch',
                style: TextStyle(
                  color: invertedColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatLastSync(DateTime? dt) {
    if (dt == null) return 'Not synced yet';
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return 'Synced just now';
    if (diff.inMinutes < 60) return 'Synced ${diff.inMinutes}m ago';
    if (diff.inHours < 24) return 'Synced ${diff.inHours}h ago';
    return 'Synced ${diff.inDays}d ago';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, _) {
        final bool isDark = widget.appState.isDarkMode;
        final bool useMaterialYou = widget.appState.useMaterialYou;
        final bool isPremiumBlack =
            !useMaterialYou && widget.appState.themePresetId == 'default_black';
        final ColorScheme scheme = Theme.of(context).colorScheme;

        final Color bgColor = isPremiumBlack
            ? (isDark ? Colors.black : const Color(0xFFF2F2F7))
            : scheme.surface;
        final Color textColor = isPremiumBlack
            ? (isDark ? Colors.white : Colors.black)
            : scheme.onSurface;
        final Color cardColor = isPremiumBlack
            ? (isDark ? const Color(0xFF141414) : Colors.white)
            : scheme.surfaceContainer;
        final Color dialogBg = isPremiumBlack
            ? (isDark ? const Color(0xFF1A1A1A) : Colors.white)
            : scheme.surfaceContainerHigh;
        final Color subTextColor = isPremiumBlack
            ? (isDark ? Colors.grey.shade400 : Colors.grey.shade600)
            : scheme.onSurfaceVariant;
        final Color primaryColor = isPremiumBlack
            ? (isDark ? Colors.white : Colors.black)
            : scheme.primary;
        final Color invertedColor = isPremiumBlack
            ? (isDark ? Colors.black : Colors.white)
            : scheme.onPrimary;
        final Color inactiveTrackColor =
            isDark ? const Color(0xFF2C2C2E) : Colors.grey.shade300;
        final Color liveColor = widget.appState.resolveLiveIndicatorColor(context);
        final Color dividerColor = isPremiumBlack
            ? (isDark ? Colors.white12 : Colors.black12)
            : scheme.outlineVariant;

        final bool isConnected =
            _availability == HealthIntegrationAvailability.available &&
            _hasPermissions &&
            widget.appState.healthConnectEnabled;
        final bool isSyncing = widget.appState.isSyncingHealth;
        final TodayHealthOverview? overview =
            widget.appState.todayHealthOverview;

        final int syncedWorkouts = widget.appState.sessionHistory
            .where((s) => s.healthData != null && s.healthData!.hasMetrics)
            .length;
        final int syncedRuns = widget.appState.runHistory
            .where((r) => r.healthData != null && r.healthData!.hasMetrics)
            .length;

        final double topPadding = MediaQuery.of(context).padding.top + 86.0;

        String headlineStatus;
        String insightText;
        String ctaLabel;
        if (_checking) {
          headlineStatus = 'Checking connectivity';
          insightText = 'Verifying Android Health Connect permissions and sensors.';
          ctaLabel = 'Checking';
        } else if (_availability ==
            HealthIntegrationAvailability.needsHealthConnectInstall) {
          headlineStatus = 'Setup required';
          insightText =
              'Install or update Google Health Connect to sync Wear OS, Galaxy Watch, Fitbit, or Garmin metrics.';
          ctaLabel = 'Install Health Connect';
        } else if (_availability ==
            HealthIntegrationAvailability.unavailable) {
          headlineStatus = 'Unavailable';
          insightText =
              'Health Connect requires Android 8.0+ with the Health Connect service enabled.';
          ctaLabel = 'Check Again';
        } else if (!isConnected) {
          headlineStatus = 'Not connected';
          insightText =
              'Connect to map watch heart rate, active calories, active minutes, and runs directly into your sessions.';
          ctaLabel = _hasPermissions ? 'Reconnect Health' : 'Connect Health';
        } else {
          headlineStatus = _formatLastSync(widget.appState.lastHealthSyncTime);
          final String sourceBadge =
              (overview != null && overview.connectedSources.isNotEmpty)
                  ? ' via ${overview.connectedSources.first}'
                  : '';
          insightText =
              '$syncedWorkouts workout(s) & $syncedRuns run(s) enriched$sourceBadge. Tap Sync to pull new watch records.';
          ctaLabel = isSyncing ? 'Syncing...' : 'Sync Now';
        }

        // Gather subtle bar heights from latest synced workout HR samples or realistic idle preview
        final List<int> recentHrBars = (() {
          for (final s in widget.appState.sessionHistory.reversed) {
            if (s.healthData != null && s.healthData!.heartRateSamples.length >= 6) {
              return s.healthData!.heartRateSamples.take(12).toList();
            }
          }
          return overview?.latestHeartRate != null
              ? [68, 74, 82, 95, 118, 126, 110, overview!.latestHeartRate!]
              : const <int>[];
        })();

        final int activeCaloriesVal = overview?.todayActiveCalories ?? 0;
        final double calArcRatio = (activeCaloriesVal / 600.0).clamp(0.0, 1.0);
        final int activeMinVal = overview?.todayActiveMinutes ?? 0;
        final int stepsVal = overview?.todaySteps ?? 0;

        final Color softInsightTint = isDark
            ? primaryColor.withValues(alpha: 0.14)
            : primaryColor.withValues(alpha: 0.08);

        return Scaffold(
          backgroundColor: bgColor,
          body: Stack(
            children: [
              Positioned.fill(
                child: ListView(
                  physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                  cacheExtent: 600,
                  padding: EdgeInsets.only(
                    top: topPadding,
                    left: 20,
                    right: 20,
                    bottom: 44,
                  ),
                  children: [
                    // Inspiration-aligned concise Overview Header
                    AnimatedEntrance(
                      index: 0,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                LivePulseDot(
                                  color: isConnected ? liveColor : subTextColor,
                                  size: 6.5,
                                  isAnimating: isConnected || isSyncing,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    widget.appState.isGoogleSignedIn
                                        ? '${widget.appState.googleAccountEmail} • $headlineStatus'
                                        : 'Health Connect • $headlineStatus',
                                    style: TextStyle(
                                      color: subTextColor,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Overview Panel',
                              style: TextStyle(
                                color: textColor,
                                fontSize: 30,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.6,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Inspiration-aligned layered Insight Hero Card
                    AnimatedEntrance(
                      index: 1,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned(
                            top: 8,
                            left: 16,
                            right: -6,
                            bottom: -4,
                            child: Container(
                              decoration: BoxDecoration(
                                color: cardColor.withValues(alpha: 0.55),
                                borderRadius: BorderRadius.circular(24),
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  cardColor,
                                  Color.alphaBlend(softInsightTint, cardColor),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: !isDark && isPremiumBlack
                                  ? [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.05),
                                        blurRadius: 16,
                                        offset: const Offset(0, 6),
                                      ),
                                    ]
                                  : [],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    HealthHeartIcon(size: 19, color: textColor),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Wearable Insights',
                                        style: TextStyle(
                                          color: textColor,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    BouncingWidget(
                                      onTap: _checking || isSyncing
                                          ? null
                                          : _handlePrimaryAction,
                                      child: Icon(
                                        Icons.north_east_rounded,
                                        color: subTextColor,
                                        size: 19,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  insightText,
                                  style: TextStyle(
                                    color: textColor.withValues(alpha: 0.92),
                                    fontSize: 16.5,
                                    height: 1.38,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Row(
                                  children: [
                                    BouncingWidget(
                                      pressedScale: 0.94,
                                      onTap: _checking || isSyncing
                                          ? null
                                          : _handlePrimaryAction,
                                      child: AnimatedContainer(
                                        duration: const Duration(milliseconds: 220),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 9,
                                        ),
                                        decoration: BoxDecoration(
                                          color: primaryColor,
                                          borderRadius: BorderRadius.circular(99),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (isSyncing)
                                              SizedBox(
                                                width: 13,
                                                height: 13,
                                                child: CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  valueColor: AlwaysStoppedAnimation(
                                                    invertedColor,
                                                  ),
                                                ),
                                              )
                                            else
                                              Icon(
                                                isConnected
                                                    ? Icons.sync_rounded
                                                    : Icons.link_rounded,
                                                size: 15,
                                                color: invertedColor,
                                              ),
                                            const SizedBox(width: 6),
                                            MicroValueSwitcher(
                                              alignment: Alignment.center,
                                              child: Text(
                                                ctaLabel,
                                                key: ValueKey('health_cta_$ctaLabel'),
                                                style: TextStyle(
                                                  color: invertedColor,
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    if (isConnected || _hasPermissions)
                                      Builder(
                                        builder: (acctCtx) => BouncingWidget(
                                          pressedScale: 0.94,
                                          onTap: () => _showSwitchAccountDialog(
                                            context,
                                            dialogBg,
                                            textColor,
                                            subTextColor,
                                            primaryColor,
                                            invertedColor,
                                            anchorContext: acctCtx,
                                          ),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 9,
                                            ),
                                            decoration: BoxDecoration(
                                              color: textColor.withValues(alpha: 0.08),
                                              borderRadius: BorderRadius.circular(99),
                                            ),
                                            child: Text(
                                              'Account',
                                              style: TextStyle(
                                                color: textColor,
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    const Spacer(),
                                    // Subtle status dots mimicking inspiration indicator bar
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        AnimatedContainer(
                                          duration: const Duration(milliseconds: 280),
                                          curve: Curves.easeOutCubic,
                                          width: isConnected ? 16 : 8,
                                          height: 4,
                                          decoration: BoxDecoration(
                                            color: isConnected ? liveColor : primaryColor,
                                            borderRadius: BorderRadius.circular(99),
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        AnimatedContainer(
                                          duration: const Duration(milliseconds: 280),
                                          curve: Curves.easeOutCubic,
                                          width: isConnected ? 5 : 10,
                                          height: 4,
                                          decoration: BoxDecoration(
                                            color: textColor.withValues(alpha: 0.2),
                                            borderRadius: BorderRadius.circular(99),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // 2x2 Minimalist Bento Metric Grid (matching inspiration proportions & mini-charts)
                    AnimatedEntrance(
                      index: 2,
                      child: Row(
                        children: [
                          Expanded(
                            child: _BentoMetricCard(
                              title: 'Active calories',
                              value: overview != null ? '$activeCaloriesVal' : '--',
                              unit: 'kcal',
                              sub: isConnected
                                  ? '$syncedWorkouts workouts synced'
                                  : 'Today total burn',
                              cardColor: cardColor,
                              textColor: textColor,
                              subTextColor: subTextColor,
                              isDark: isDark,
                              isPremiumBlack: isPremiumBlack,
                              visual: CustomPaint(
                                painter: _BentoArcGaugePainter(
                                  progress: calArcRatio > 0 ? calArcRatio : 0.62,
                                  color: primaryColor,
                                  trackColor: textColor.withValues(alpha: 0.1),
                                  active: isConnected && activeCaloriesVal > 0,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _BentoMetricCard(
                              title: 'Heart rate',
                              value: overview?.latestHeartRate != null
                                  ? '${overview!.latestHeartRate}'
                                  : '--',
                              unit: 'bpm',
                              sub: overview?.latestHeartRateSource ?? 'Sensor ready',
                              cardColor: cardColor,
                              textColor: textColor,
                              subTextColor: subTextColor,
                              isDark: isDark,
                              isPremiumBlack: isPremiumBlack,
                              visual: CustomPaint(
                                painter: _BentoSpectrumPainter(
                                  samples: recentHrBars,
                                  color: const Color(0xFFEF4444),
                                  mutedColor: textColor.withValues(alpha: 0.12),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    AnimatedEntrance(
                      index: 3,
                      child: Row(
                        children: [
                          Expanded(
                            child: _BentoMetricCard(
                              title: 'Active time',
                              value: overview != null ? '$activeMinVal' : '--',
                              unit: 'min',
                              sub: '$syncedRuns runs matched',
                              cardColor: cardColor,
                              textColor: textColor,
                              subTextColor: subTextColor,
                              isDark: isDark,
                              isPremiumBlack: isPremiumBlack,
                              visual: CustomPaint(
                                painter: _BentoWaveBarsPainter(
                                  intensity: (activeMinVal / 60.0).clamp(0.15, 1.0),
                                  color: liveColor,
                                  mutedColor: textColor.withValues(alpha: 0.12),
                                  active: isConnected,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _BentoMetricCard(
                              title: 'Daily steps',
                              value: overview != null ? '$stepsVal' : '--',
                              unit: '',
                              sub: overview?.latestWeightKg != null
                                  ? '${overview!.latestWeightKg!.toStringAsFixed(1)} kg profile'
                                  : 'Watch & phone',
                              cardColor: cardColor,
                              textColor: textColor,
                              subTextColor: subTextColor,
                              isDark: isDark,
                              isPremiumBlack: isPremiumBlack,
                              visual: CustomPaint(
                                painter: _BentoSparklinePainter(
                                  progress: (stepsVal / 10000.0).clamp(0.08, 1.0),
                                  color: primaryColor,
                                  mutedColor: textColor.withValues(alpha: 0.15),
                                  active: isConnected && stepsVal > 0,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 18),

                    // Clean Sync & Account Controls
                    AnimatedEntrance(
                      index: 4,
                      child: Container(
                        decoration: BoxDecoration(
                          color: cardColor,
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: !isDark && isPremiumBlack
                              ? [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.05),
                                    blurRadius: 10,
                                  ),
                                ]
                              : [],
                        ),
                        child: Column(
                          children: [
                            _buildSwitchTile(
                              icon: Icons.autorenew_rounded,
                              title: 'Auto-Sync Sessions',
                              subtitle: 'Map HR, calories & active mins after workouts',
                              value: widget.appState.healthConnectEnabled,
                              activeTrackColor: primaryColor,
                              thumbColor: invertedColor,
                              inactiveTrackColor: inactiveTrackColor,
                              textColor: textColor,
                              subTextColor: subTextColor,
                              onChanged: (val) async {
                                HapticFeedback.selectionClick();
                                if (val && !_hasPermissions) {
                                  await _handlePrimaryAction();
                                } else {
                                  widget.appState.setHealthConnectEnabled(val);
                                }
                              },
                            ),
                            Divider(height: 1, color: dividerColor, indent: 54),
                            _buildSwitchTile(
                              icon: Icons.directions_run_rounded,
                              title: 'Sync Running Activities',
                              subtitle: '2-way sync runs with Health Connect',
                              value: widget.appState.autoSyncRunsToHealth,
                              activeTrackColor: primaryColor,
                              thumbColor: invertedColor,
                              inactiveTrackColor: inactiveTrackColor,
                              textColor: textColor,
                              subTextColor: subTextColor,
                              onChanged: (val) async {
                                HapticFeedback.selectionClick();
                                await widget.appState.setAutoSyncRunsToHealth(val);
                              },
                            ),
                            Divider(height: 1, color: dividerColor, indent: 54),
                            _buildSwitchTile(
                              icon: Icons.restaurant_rounded,
                              title: 'Sync Food & Nutrition',
                              subtitle: 'Write logged calories & macros to Health Connect',
                              value: widget.appState.autoSyncNutritionToHealth,
                              activeTrackColor: primaryColor,
                              thumbColor: invertedColor,
                              inactiveTrackColor: inactiveTrackColor,
                              textColor: textColor,
                              subTextColor: subTextColor,
                              onChanged: (val) async {
                                HapticFeedback.selectionClick();
                                await widget.appState.setAutoSyncNutritionToHealth(val);
                              },
                            ),
                            Divider(height: 1, color: dividerColor, indent: 54),
                            _buildSwitchTile(
                              icon: Icons.watch_outlined,
                              title: 'Import Watch Workouts',
                              subtitle: 'Pull standalone watch workouts into History',
                              value: _importWatchWorkouts,
                              activeTrackColor: primaryColor,
                              thumbColor: invertedColor,
                              inactiveTrackColor: inactiveTrackColor,
                              textColor: textColor,
                              subTextColor: subTextColor,
                              onChanged: (val) {
                                HapticFeedback.selectionClick();
                                setState(() => _importWatchWorkouts = val);
                              },
                            ),
                            Divider(height: 1, color: dividerColor, indent: 54),
                            BouncingWidget(
                              pressedScale: 0.97,
                              onTap: () => widget.appState
                                  .openHealthConnectSystemSettings(),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 14,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.admin_panel_settings_outlined,
                                      color: textColor,
                                      size: 21,
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Text(
                                        'Health Connect App Permissions',
                                        style: TextStyle(
                                          color: textColor,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Icon(
                                      Icons.open_in_new_rounded,
                                      color: subTextColor,
                                      size: 16,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (isConnected || _hasPermissions) ...[
                              Divider(height: 1, color: dividerColor, indent: 54),
                              BouncingWidget(
                                pressedScale: 0.97,
                                onTap: () async {
                                  HapticFeedback.mediumImpact();
                                  await widget.appState
                                      .signOutAndSwitchHealthAccount(
                                    openSystemHealthSettings: true,
                                  );
                                  await _refreshStatus();
                                },
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 18,
                                    vertical: 15,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.logout_rounded,
                                        color: Colors.redAccent,
                                        size: 21,
                                      ),
                                      SizedBox(width: 14),
                                      Expanded(
                                        child: Text(
                                          'Sign Out & Switch Google Account',
                                          style: TextStyle(
                                            color: Colors.redAccent,
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Sticky Header (uses lightweight Container by default, or optional Frosted Glass)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: AppFrostedSurface(
                  enabled: widget.appState.frostedBlurEnabled,
                  intensity: widget.appState.blurIntensity,
                  baseColor: bgColor.withValues(alpha: 0.94),
                  isDark: isDark,
                  border: widget.appState.frostedBlurEnabled
                      ? Border(
                          bottom: BorderSide(
                            color: (isDark ? Colors.white : Colors.black).withValues(alpha: isDark ? 0.08 : 0.06),
                            width: 0.6,
                          ),
                        )
                      : null,
                  padding: EdgeInsets.only(
                    top: MediaQuery.of(context).padding.top + 14,
                    left: 20,
                    right: 20,
                    bottom: 12,
                  ),
                  child: Row(
                        children: [
                          BouncingWidget(
                            onTap: () => Navigator.pop(context),
                            child: CircleAvatar(
                              radius: 20,
                              backgroundColor: cardColor,
                              child: Icon(
                                Icons.arrow_back_ios_new,
                                color: textColor,
                                size: 17,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          HealthHeartIcon(size: 24, color: textColor),
                          const Spacer(),
                          if (isConnected || _hasPermissions) ...[
                            Builder(
                              builder: (swCtx) => BouncingWidget(
                                onTap: () => _showSwitchAccountDialog(
                                  context,
                                  dialogBg,
                                  textColor,
                                  subTextColor,
                                  primaryColor,
                                  invertedColor,
                                  anchorContext: swCtx,
                                ),
                                child: CircleAvatar(
                                  radius: 20,
                                  backgroundColor: cardColor,
                                  child: Icon(
                                    Icons.manage_accounts_outlined,
                                    color: textColor,
                                    size: 19,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          BouncingWidget(
                            onTap: isSyncing
                                ? null
                                : () => _refreshStatus(spinIcon: true),
                            child: CircleAvatar(
                              radius: 20,
                              backgroundColor: cardColor,
                              child: AnimatedRotation(
                                turns: _refreshSpinTurns.toDouble(),
                                duration: const Duration(milliseconds: 520),
                                curve: const Cubic(0.16, 1.0, 0.3, 1.0),
                                child: Icon(
                                  Icons.refresh_rounded,
                                  color: textColor,
                                  size: 19,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSwitchTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required Color activeTrackColor,
    required Color thumbColor,
    required Color inactiveTrackColor,
    required Color textColor,
    required Color subTextColor,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      child: Row(
        children: [
          Icon(icon, color: textColor, size: 21),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(color: subTextColor, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          CupertinoSwitch(
            value: value,
            activeTrackColor: activeTrackColor,
            thumbColor: thumbColor,
            inactiveTrackColor: inactiveTrackColor,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _BentoMetricCard extends StatelessWidget {
  final String title;
  final String value;
  final String unit;
  final String sub;
  final Color cardColor;
  final Color textColor;
  final Color subTextColor;
  final bool isDark;
  final bool isPremiumBlack;
  final Widget visual;

  const _BentoMetricCard({
    required this.title,
    required this.value,
    required this.unit,
    required this.sub,
    required this.cardColor,
    required this.textColor,
    required this.subTextColor,
    required this.isDark,
    required this.isPremiumBlack,
    required this.visual,
  });

  @override
  Widget build(BuildContext context) {
    return BouncingWidget(
      pressedScale: 0.96,
      onTap: () => HapticFeedback.selectionClick(),
      child: Container(
        height: 162,
        padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(22),
        boxShadow: !isDark && isPremiumBlack
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.045),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ]
            : [],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: subTextColor,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  switchInCurve: Curves.easeOutCubic,
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: ScaleTransition(
                      scale: Tween<double>(begin: 0.94, end: 1.0).animate(anim),
                      alignment: Alignment.centerLeft,
                      child: child,
                    ),
                  ),
                  child: Text(
                    value,
                    key: ValueKey('bento_${title}_$value'),
                    style: TextStyle(
                      color: textColor,
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.6,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              if (unit.isNotEmpty) ...[
                const SizedBox(width: 4),
                Text(
                  unit,
                  style: TextStyle(
                    color: subTextColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            style: TextStyle(color: subTextColor, fontSize: 11),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const Spacer(),
          SizedBox(
            height: 36,
            width: double.infinity,
            child: RepaintBoundary(child: visual),
          ),
        ],
      ),
      ),
    );
  }
}

class _BentoArcGaugePainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color trackColor;
  final bool active;

  _BentoArcGaugePainter({
    required this.progress,
    required this.color,
    required this.trackColor,
    required this.active,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width * 0.5, size.height * 1.15);
    final double radius = math.min(size.width * 0.42, size.height * 1.05);
    final Rect arcRect = Rect.fromCircle(center: center, radius: radius);

    final Paint trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;

    final Paint progPaint = Paint()
      ..color = active ? color : color.withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(arcRect, math.pi * 1.12, math.pi * 0.76, false, trackPaint);
    canvas.drawArc(
      arcRect,
      math.pi * 1.12,
      math.pi * 0.76 * progress.clamp(0.08, 1.0),
      false,
      progPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _BentoArcGaugePainter old) =>
      old.progress != progress ||
      old.active != active ||
      old.color != color ||
      old.trackColor != trackColor;
}

class _BentoSpectrumPainter extends CustomPainter {
  final List<int> samples;
  final Color color;
  final Color mutedColor;

  _BentoSpectrumPainter({
    required this.samples,
    required this.color,
    required this.mutedColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const int count = 12;
    final double gap = size.width / count;
    final bool hasData = samples.isNotEmpty;
    final int minV = hasData ? samples.reduce(math.min) : 60;
    final int maxV = hasData ? math.max(minV + 10, samples.reduce(math.max)) : 160;

    for (int i = 0; i < count; i++) {
      final double norm = hasData
          ? (((samples[i % samples.length] - minV) / (maxV - minV)) * 0.7 + 0.3)
              .clamp(0.2, 1.0)
          : (0.28 + 0.45 * math.sin(i * 0.7).abs());
      final double h = size.height * norm;
      final double x = i * gap + gap * 0.35;
      final RRect rRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, size.height - h, 3.2, h),
        const Radius.circular(2),
      );
      final Paint p = Paint()
        ..color = hasData ? color.withValues(alpha: 0.4 + norm * 0.6) : mutedColor;
      canvas.drawRRect(rRect, p);
    }
  }

  @override
  bool shouldRepaint(covariant _BentoSpectrumPainter old) {
    if (old.color != color ||
        old.mutedColor != mutedColor ||
        old.samples.length != samples.length) {
      return true;
    }
    if (identical(old.samples, samples)) return false;
    for (int i = 0; i < samples.length; i++) {
      if (old.samples[i] != samples[i]) return true;
    }
    return false;
  }
}

class _BentoWaveBarsPainter extends CustomPainter {
  final double intensity;
  final Color color;
  final Color mutedColor;
  final bool active;

  _BentoWaveBarsPainter({
    required this.intensity,
    required this.color,
    required this.mutedColor,
    required this.active,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const List<double> wave = [0.35, 0.75, 0.5, 0.9, 0.45, 0.82, 0.38, 0.65, 0.42];
    final double step = size.width / wave.length;
    for (int i = 0; i < wave.length; i++) {
      final double h = size.height * wave[i] * (0.5 + 0.5 * intensity);
      final double top = (size.height - h) * 0.5;
      final RRect capsule = RRect.fromRectAndRadius(
        Rect.fromLTWH(i * step + step * 0.32, top, 3.5, h),
        const Radius.circular(99),
      );
      canvas.drawRRect(
        capsule,
        Paint()..color = active ? color.withValues(alpha: 0.75) : mutedColor,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BentoWaveBarsPainter old) =>
      old.intensity != intensity ||
      old.active != active ||
      old.color != color ||
      old.mutedColor != mutedColor;
}

class _BentoSparklinePainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color mutedColor;
  final bool active;

  _BentoSparklinePainter({
    required this.progress,
    required this.color,
    required this.mutedColor,
    required this.active,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Path p = Path();
    const List<double> pts = [0.75, 0.55, 0.68, 0.32, 0.48, 0.22, 0.35];
    final int len = pts.length;
    Offset highlightPt = Offset(size.width * 0.78, size.height * 0.25);

    for (int i = 0; i < len; i++) {
      final double x = (i / (len - 1)) * size.width;
      final double y = size.height * (pts[i] * (1.1 - progress * 0.35)).clamp(0.12, 0.9);
      if (i == 0) {
        p.moveTo(x, y);
      } else {
        final double prevX = ((i - 1) / (len - 1)) * size.width;
        final double prevY =
            size.height * (pts[i - 1] * (1.1 - progress * 0.35)).clamp(0.12, 0.9);
        p.cubicTo(
          (prevX + x) * 0.5,
          prevY,
          (prevX + x) * 0.5,
          y,
          x,
          y,
        );
      }
      if (i == len - 2) {
        highlightPt = Offset(x, y);
      }
    }

    canvas.drawPath(
      p,
      Paint()
        ..color = active ? color.withValues(alpha: 0.75) : mutedColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round,
    );

    canvas.drawCircle(
      highlightPt,
      4.2,
      Paint()..color = active ? color : mutedColor,
    );
  }

  @override
  bool shouldRepaint(covariant _BentoSparklinePainter old) =>
      old.progress != progress ||
      old.active != active ||
      old.color != color ||
      old.mutedColor != mutedColor;
}
