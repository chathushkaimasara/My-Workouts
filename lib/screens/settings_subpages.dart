import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../state/workout_state.dart';
import '../widgets/anchored_popup.dart';
import '../widgets/animated_entrance.dart';
import '../widgets/body_profile_dialog.dart';
import '../widgets/bouncing_widget.dart';
import '../widgets/high_craft_transitions.dart';
import 'measurements_page.dart';

class _SubpageColors {
  final bool isDark;
  final bool isPremiumBlack;
  final Color bgColor;
  final Color cardColor;
  final Color textColor;
  final Color subTextColor;
  final Color dividerColor;
  final Color activeToggleColor;
  final Color activeThumbColor;
  final Color inactiveTrackColor;
  final Color dialogBg;
  final Color accent;
  final Color onAccent;

  const _SubpageColors({
    required this.isDark,
    required this.isPremiumBlack,
    required this.bgColor,
    required this.cardColor,
    required this.textColor,
    required this.subTextColor,
    required this.dividerColor,
    required this.activeToggleColor,
    required this.activeThumbColor,
    required this.inactiveTrackColor,
    required this.dialogBg,
    required this.accent,
    required this.onAccent,
  });

  factory _SubpageColors.of(BuildContext context, WorkoutState s) {
    final bool isDark = s.isDarkMode;
    final bool useMaterialYou = s.useMaterialYou;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isPremiumBlack = !useMaterialYou && s.themePresetId == 'default_black';
    return _SubpageColors(
      isDark: isDark,
      isPremiumBlack: isPremiumBlack,
      bgColor: isPremiumBlack
          ? (isDark ? Colors.black : const Color(0xFFF2F2F7))
          : scheme.surface,
      cardColor: isPremiumBlack
          ? (isDark ? const Color(0xFF1C1C1E) : Colors.white)
          : scheme.surfaceContainer,
      textColor: isPremiumBlack
          ? (isDark ? Colors.white : Colors.black)
          : scheme.onSurface,
      subTextColor: isPremiumBlack
          ? (isDark ? const Color(0xFF8E8E93) : const Color(0xFF6E6E73))
          : scheme.onSurfaceVariant,
      dividerColor: isPremiumBlack
          ? (isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.07))
          : scheme.outlineVariant.withValues(alpha: 0.4),
      activeToggleColor: isPremiumBlack
          ? (isDark ? Colors.white : Colors.black)
          : scheme.primary,
      activeThumbColor: isPremiumBlack
          ? (isDark ? Colors.black : Colors.white)
          : scheme.onPrimary,
      inactiveTrackColor: isPremiumBlack
          ? (isDark
              ? Colors.white.withValues(alpha: 0.16)
              : Colors.black.withValues(alpha: 0.12))
          : scheme.surfaceContainerHighest,
      dialogBg: isPremiumBlack
          ? (isDark ? const Color(0xFF141416) : Colors.white)
          : scheme.surfaceContainerHigh,
      accent: isPremiumBlack
          ? (isDark ? Colors.white : Colors.black)
          : scheme.primary,
      onAccent: isPremiumBlack
          ? (isDark ? Colors.black : Colors.white)
          : scheme.onPrimary,
    );
  }
}

Widget _subpageHeader(BuildContext context, String title, _SubpageColors c) {
  final double topPad = MediaQuery.paddingOf(context).top;
  return Padding(
    padding: EdgeInsets.fromLTRB(16, topPad + 12, 16, 12),
    child: Row(
      children: [
        BouncingWidget(
          onTap: () => Navigator.pop(context),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: c.cardColor,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.arrow_back_ios_new_rounded,
              color: c.textColor,
              size: 18,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              color: c.textColor,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    ),
  );
}

Widget _subpageLabel(String text, _SubpageColors c) {
  return Padding(
    padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
    child: Text(
      text.toUpperCase(),
      style: TextStyle(
        color: c.subTextColor,
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.8,
      ),
    ),
  );
}

Widget _toggleRow({
  Key? key,
  required IconData icon,
  required String title,
  required bool value,
  required VoidCallback onToggle,
  required _SubpageColors c,
}) {
  return BouncingWidget(
    key: key,
    pressedScale: 0.985,
    releaseOvershoot: 1.0,
    onTap: onToggle,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      child: Row(
        children: [
          Icon(icon, color: c.textColor, size: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                color: c.textColor,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 10),
          CupertinoSwitch(
            value: value,
            activeTrackColor: c.activeToggleColor,
            thumbColor: c.activeThumbColor,
            inactiveTrackColor: c.inactiveTrackColor,
            onChanged: (_) => onToggle(),
          ),
        ],
      ),
    ),
  );
}

/// Dedicated Profile & Body page opened by tapping the profile rectangle at the top of Settings.
/// Consolidates avatar editing, rename, global gender (Male/Female), Body Measurements, and Calorie Profile.
class ProfileAndBodySettingsPage extends StatelessWidget {
  final WorkoutState appState;
  final VoidCallback onPickAvatar;
  final VoidCallback onEditName;

  const ProfileAndBodySettingsPage({
    super.key,
    required this.appState,
    required this.onPickAvatar,
    required this.onEditName,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final c = _SubpageColors.of(context, appState);
        final double bottomPad = MediaQuery.paddingOf(context).bottom;
        final String displayName =
            appState.userName.trim().isNotEmpty ? appState.userName.trim() : 'My Name';
        final String? avatarPath = appState.effectiveProfileImagePath;
        final String? remotePhoto = appState.googleAccountPhotoUrl;
        final bool hasLocalAvatar =
            avatarPath != null && File(avatarPath).existsSync();
        final bool hasRemoteAvatar =
            !hasLocalAvatar && remotePhoto != null && remotePhoto.isNotEmpty;
        final String sex = appState.profileSex;
        final String profileSummary = appState.hasCalorieProfile
            ? '${appState.effectiveWeightKg.round()} kg · ${appState.effectiveHeightCm.round()} cm'
            : 'Set up';

        return Scaffold(
          backgroundColor: c.bgColor,
          body: Column(
            children: [
              _subpageHeader(context, 'Profile & Body', c),
              Expanded(
                child: ListView(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(18, 6, 18, bottomPad + 24),
                  children: [
                    // Avatar + Name card
                    AnimatedEntrance(
                      index: 0,
                      delay: const Duration(milliseconds: 40),
                      slideOffset: 14,
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: c.cardColor,
                          borderRadius: BorderRadius.circular(24),
                        ),
                      child: Row(
                        children: [
                          BouncingWidget(
                            key: const Key('profile_subpage_avatar_btn'),
                            onTap: onPickAvatar,
                            child: Stack(
                              alignment: Alignment.bottomRight,
                              children: [
                                CircleAvatar(
                                  radius: 36,
                                  backgroundColor: c.isDark
                                      ? Colors.white.withValues(alpha: 0.08)
                                      : Colors.black.withValues(alpha: 0.06),
                                  backgroundImage: hasLocalAvatar
                                      ? ResizeImage(FileImage(File(avatarPath)), width: 180)
                                      : (hasRemoteAvatar
                                          ? ResizeImage(NetworkImage(remotePhoto), width: 180)
                                          : null),
                                  child: (!hasLocalAvatar && !hasRemoteAvatar)
                                      ? Icon(Icons.person_rounded, color: c.subTextColor, size: 36)
                                      : null,
                                ),
                                Container(
                                  padding: const EdgeInsets.all(5),
                                  decoration: BoxDecoration(
                                    color: c.accent,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: c.cardColor, width: 2.5),
                                  ),
                                  child: Icon(
                                    Icons.camera_alt_rounded,
                                    color: c.onAccent,
                                    size: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: BouncingWidget(
                              key: const Key('profile_subpage_name_btn'),
                              onTap: onEditName,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          displayName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: c.textColor,
                                            fontSize: 20,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Icon(Icons.edit_rounded, color: c.subTextColor, size: 15),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'Tap photo or name to update',
                                    style: TextStyle(color: c.subTextColor, fontSize: 12.5),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    ),

                    const SizedBox(height: 22),
                    _subpageLabel('Gender', c),
                    AnimatedEntrance(
                      index: 1,
                      delay: const Duration(milliseconds: 40),
                      slideOffset: 14,
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: c.cardColor,
                          borderRadius: BorderRadius.circular(22),
                        ),
                      child: Row(
                        children: [
                          for (final opt in const [
                            ('male', 'Male', Icons.male_rounded),
                            ('female', 'Female', Icons.female_rounded),
                          ])
                            Expanded(
                              child: BouncingWidget(
                                key: Key('settings_gender_${opt.$1}'),
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  appState.setProfileSex(opt.$1);
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  curve: Curves.easeOutCubic,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  decoration: BoxDecoration(
                                    color: sex == opt.$1
                                        ? c.accent
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        opt.$3,
                                        size: 18,
                                        color: sex == opt.$1
                                            ? c.onAccent
                                            : c.subTextColor,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        opt.$2,
                                        style: TextStyle(
                                          color: sex == opt.$1
                                              ? c.onAccent
                                              : c.textColor,
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 8, 8, 22),
                      child: Text(
                        'Automatically selects the default body model across My Body, exercise animations, and calorie formulas. You can still switch manually anytime.',
                        style: TextStyle(color: c.subTextColor, fontSize: 12, height: 1.4),
                      ),
                    ),

                    _subpageLabel('Body & Calorie Profile', c),
                    AnimatedEntrance(
                      index: 2,
                      delay: const Duration(milliseconds: 40),
                      slideOffset: 14,
                      child: Container(
                        decoration: BoxDecoration(
                          color: c.cardColor,
                          borderRadius: BorderRadius.circular(22),
                        ),
                      child: Column(
                        children: [
                          BouncingWidget(
                            key: const Key('profile_subpage_measurements_btn'),
                            onTap: () => Navigator.push(
                              context,
                              buildSlidePageRoute(
                                builder: (_) => MeasurementsPage(appState: appState),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                              child: Row(
                                children: [
                                  Icon(Icons.straighten, color: c.textColor, size: 22),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Body Measurements',
                                          style: TextStyle(
                                            color: c.textColor,
                                            fontSize: 16,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Chest, arms, waist & custom metrics',
                                          style: TextStyle(
                                            color: c.subTextColor,
                                            fontSize: 12.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(Icons.arrow_forward_ios, color: c.subTextColor, size: 15),
                                ],
                              ),
                            ),
                          ),
                          Divider(height: 1, color: c.dividerColor, indent: 54),
                          Builder(
                            builder: (bodyProfCtx) => BouncingWidget(
                              key: const Key('profile_subpage_calorie_btn'),
                              onTap: () => showBodyProfileDialog(
                                context: context,
                                appState: appState,
                                anchorContext: bodyProfCtx,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.monitor_weight_outlined,
                                      color: c.textColor,
                                      size: 22,
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Text(
                                        'Calorie Profile',
                                        style: TextStyle(
                                          color: c.textColor,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      profileSummary,
                                      style: TextStyle(color: c.subTextColor, fontSize: 13.5),
                                    ),
                                    const SizedBox(width: 8),
                                    Icon(Icons.arrow_forward_ios, color: c.subTextColor, size: 15),
                                  ],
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
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Consolidated Homescreen customization page (toggles + reorder widgets).
class HomescreenSettingsPage extends StatelessWidget {
  final WorkoutState appState;
  final void Function(BuildContext anchorContext) onReorderWidgets;

  const HomescreenSettingsPage({
    super.key,
    required this.appState,
    required this.onReorderWidgets,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final c = _SubpageColors.of(context, appState);
        final double bottomPad = MediaQuery.paddingOf(context).bottom;
        final String orderSummary = appState.homeWidgetOrder
            .map((item) => item == 'quote'
                ? 'Quote'
                : (item == 'calendar' ? 'Calendar' : 'Timer'))
            .join(' · ');

        return Scaffold(
          backgroundColor: c.bgColor,
          body: Column(
            children: [
              _subpageHeader(context, 'Homescreen', c),
              Expanded(
                child: ListView(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(18, 6, 18, bottomPad + 24),
                  children: [
                    _subpageLabel('Widgets & Behavior', c),
                    AnimatedEntrance(
                      index: 0,
                      delay: const Duration(milliseconds: 40),
                      slideOffset: 14,
                      child: Container(
                        decoration: BoxDecoration(
                          color: c.cardColor,
                          borderRadius: BorderRadius.circular(22),
                        ),
                      child: Column(
                        children: [
                          _toggleRow(
                            key: const Key('settings_toggle_calendar_sort'),
                            icon: Icons.event_available_rounded,
                            title: 'Sort Schedule by Calendar Day',
                            value: appState.calendarSortEnabled,
                            onToggle: appState.toggleCalendarSort,
                            c: c,
                          ),
                          Divider(height: 1, color: c.dividerColor, indent: 54),
                          _toggleRow(
                            icon: Icons.format_quote,
                            title: 'Motivational Quote',
                            value: appState.showQuote,
                            onToggle: appState.toggleQuote,
                            c: c,
                          ),
                          Divider(height: 1, color: c.dividerColor, indent: 54),
                          _toggleRow(
                            icon: Icons.calendar_month,
                            title: 'Calendar',
                            value: appState.showCalendar,
                            onToggle: appState.toggleCalendar,
                            c: c,
                          ),
                          Divider(height: 1, color: c.dividerColor, indent: 54),
                          _toggleRow(
                            icon: Icons.timer_outlined,
                            title: 'Rest Timer',
                            value: appState.showTimer,
                            onToggle: appState.toggleTimer,
                            c: c,
                          ),
                          Divider(height: 1, color: c.dividerColor, indent: 54),
                          Builder(
                            builder: (orderCtx) => BouncingWidget(
                              key: const Key('settings_reorder_widgets'),
                              onTap: () => onReorderWidgets(orderCtx),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                                child: Row(
                                  children: [
                                    Icon(Icons.reorder_rounded, color: c.textColor, size: 22),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Text(
                                        'Reorder Widgets',
                                        style: TextStyle(
                                          color: c.textColor,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Flexible(
                                      child: CraftStateSwap(
                                        child: Text(
                                          orderSummary,
                                          key: ValueKey('home_order_$orderSummary'),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(color: c.subTextColor, fontSize: 13),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Icon(Icons.arrow_forward_ios, color: c.subTextColor, size: 15),
                                  ],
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
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Consolidated Navigation Pages customization page (visibility toggles + reorder tabs).
class NavigationSettingsPage extends StatelessWidget {
  final WorkoutState appState;
  final void Function(BuildContext anchorContext) onReorderTabs;

  const NavigationSettingsPage({
    super.key,
    required this.appState,
    required this.onReorderTabs,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final c = _SubpageColors.of(context, appState);
        final double bottomPad = MediaQuery.paddingOf(context).bottom;
        String tabLabel(String id) => switch (id) {
              'running' => 'Run',
              'nutrition' => 'Food',
              'measurements' => 'Body',
              'progress' => 'Progress',
              _ => 'Home',
            };
        final String summary = appState.navTabOrder.map(tabLabel).join(' · ');

        return Scaffold(
          backgroundColor: c.bgColor,
          body: Column(
            children: [
              _subpageHeader(context, 'Navigation Pages', c),
              Expanded(
                child: ListView(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(18, 6, 18, bottomPad + 24),
                  children: [
                    _subpageLabel('Tabs & Order', c),
                    AnimatedEntrance(
                      index: 0,
                      delay: const Duration(milliseconds: 40),
                      slideOffset: 14,
                      child: Container(
                        decoration: BoxDecoration(
                          color: c.cardColor,
                          borderRadius: BorderRadius.circular(22),
                        ),
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                            child: Row(
                              children: [
                                Icon(Icons.fitness_center_rounded, color: c.subTextColor, size: 22),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Text(
                                    'Home',
                                    style: TextStyle(
                                      color: c.textColor,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Text(
                                  'Always on',
                                  style: TextStyle(color: c.subTextColor, fontSize: 12.5),
                                ),
                              ],
                            ),
                          ),
                          Divider(height: 1, color: c.dividerColor, indent: 54),
                          _toggleRow(
                            key: const Key('settings_toggle_nav_running'),
                            icon: Icons.directions_run_rounded,
                            title: 'Running',
                            value: appState.showRunningTab,
                            onToggle: appState.toggleRunningTab,
                            c: c,
                          ),
                          Divider(height: 1, color: c.dividerColor, indent: 54),
                          _toggleRow(
                            key: const Key('settings_toggle_nav_nutrition'),
                            icon: Icons.restaurant_rounded,
                            title: 'Nutrition',
                            value: appState.showNutritionTab,
                            onToggle: appState.toggleNutritionTab,
                            c: c,
                          ),
                          Divider(height: 1, color: c.dividerColor, indent: 54),
                          _toggleRow(
                            key: const Key('settings_toggle_nav_measurements'),
                            icon: Icons.straighten,
                            title: 'Measurements',
                            value: appState.showMeasurementsTab,
                            onToggle: appState.toggleMeasurementsTab,
                            c: c,
                          ),
                          Divider(height: 1, color: c.dividerColor, indent: 54),
                          _toggleRow(
                            key: const Key('settings_toggle_nav_progress'),
                            icon: Icons.show_chart_rounded,
                            title: 'Progress',
                            value: appState.showProgressTab,
                            onToggle: appState.toggleProgressTab,
                            c: c,
                          ),
                          Divider(height: 1, color: c.dividerColor, indent: 54),
                          Builder(
                            builder: (orderCtx) => BouncingWidget(
                              key: const Key('settings_reorder_nav_tabs'),
                              onTap: () => onReorderTabs(orderCtx),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                                child: Row(
                                  children: [
                                    Icon(Icons.reorder_rounded, color: c.textColor, size: 22),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Text(
                                        'Reorder Tabs',
                                        style: TextStyle(
                                          color: c.textColor,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Flexible(
                                      child: CraftStateSwap(
                                        child: Text(
                                          summary,
                                          key: ValueKey('nav_order_$summary'),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(color: c.subTextColor, fontSize: 12.5),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Icon(Icons.arrow_forward_ios, color: c.subTextColor, size: 15),
                                  ],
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
              ),
            ],
          ),
        );
      },
    );
  }
}
