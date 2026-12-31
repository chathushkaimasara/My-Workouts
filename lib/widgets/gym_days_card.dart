import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../state/workout_state.dart';
import 'anchored_popup.dart';
import 'bouncing_widget.dart';
import 'high_craft_transitions.dart';

class GymDaysCard extends StatefulWidget {
  final WorkoutState appState;
  final bool isDark;
  final bool useMaterialYou;
  final bool isPremiumBlack;
  final ColorScheme scheme;
  final Color cardColor;
  final Color dialogBg;
  final Color textColor;
  final Color subTextColor;

  const GymDaysCard({
    super.key,
    required this.appState,
    required this.isDark,
    required this.useMaterialYou,
    required this.isPremiumBlack,
    required this.scheme,
    required this.cardColor,
    required this.dialogBg,
    required this.textColor,
    required this.subTextColor,
  });

  @override
  State<GymDaysCard> createState() => _GymDaysCardState();
}

class _GymDaysCardState extends State<GymDaysCard> {
  static const List<String> _monthShortNames = [
    'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN',
    'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC',
  ];

  static const List<String> _monthFullNames = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  late int _selectedYear;
  int _todayBurstCount = 0;

  @override
  void initState() {
    super.initState();
    _selectedYear = DateTime.now().year;
  }

  Color _contrastOn(Color bg) =>
      bg.computeLuminance() > 0.52 ? Colors.black : Colors.white;

  void _showColorPickerDialog(BuildContext? anchorContext) {
    showAnchoredGeneralDialog(
      context: context,
      anchorContext: anchorContext,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: widget.dialogBg,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: PopupStaggerItem(
          index: 0,
          child: Text(
            'Heatmap Color',
            style: TextStyle(color: widget.textColor, fontWeight: FontWeight.bold),
          ),
        ),
        content: PopupStaggerItem(
          index: 1,
          child: SizedBox(
            width: 300,
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: WorkoutState.gymDayColorPresets.map((preset) {
                final bool isSelected =
                    widget.appState.gymDayColorValue == preset.colorValue;
                final Color dotColor = preset.colorValue == 0
                    ? (widget.useMaterialYou
                        ? widget.scheme.primary
                        : (widget.isPremiumBlack
                            ? (widget.isDark ? Colors.white : Colors.black)
                            : widget.scheme.primary))
                    : Color(preset.colorValue);

                return BouncingWidget(
                  pressedScale: 0.90,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    widget.appState.setGymDayColor(preset.colorValue);
                    Navigator.pop(dialogCtx);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? dotColor.withValues(alpha: 0.18)
                          : widget.textColor.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isSelected ? dotColor : Colors.transparent,
                        width: 1.5,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            color: dotColor,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          preset.name,
                          style: TextStyle(
                            color: widget.textColor,
                            fontSize: 13,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        actions: [
          BouncingWidget(
            onTap: () => Navigator.pop(dialogCtx),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Text(
                'Done',
                style: TextStyle(
                  color: widget.textColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showMonthDetailDialog({
    required int year,
    required int month,
    required Color accentColor,
    BuildContext? anchorContext,
  }) {
    final DateTime now = DateTime.now();
    final DateTime todayOnly = DateTime(now.year, now.month, now.day);
    final int daysInMonth = DateUtils.getDaysInMonth(year, month);
    final int leadingEmpty = DateTime(year, month, 1).weekday - 1;

    showAnchoredGeneralDialog(
      context: context,
      anchorContext: anchorContext,
      builder: (dialogCtx) => ListenableBuilder(
        listenable: widget.appState,
        builder: (context, _) {
          final int monthCount = widget.appState.gymDayCountForMonth(year, month);
          final Color liveAccent = widget.appState.resolveGymDayColor(context);
          final Color onAccent = _contrastOn(liveAccent);
          final Color emptyCellBg = widget.isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.05);

          return AlertDialog(
            backgroundColor: widget.dialogBg,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            title: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_monthFullNames[month - 1]} $year',
                        style: TextStyle(
                          color: widget.textColor,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Tap any day to mark or remove',
                        style: TextStyle(
                          color: widget.subTextColor,
                          fontSize: 12.5,
                          fontWeight: FontWeight.normal,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: liveAccent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$monthCount ${monthCount == 1 ? "day" : "days"}',
                    style: TextStyle(
                      color: liveAccent,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 310,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: const ['M', 'T', 'W', 'T', 'F', 'S', 'S']
                        .map(
                          (d) => Expanded(
                            child: Center(
                              child: Padding(
                                padding: EdgeInsets.only(bottom: 8),
                                child: Text(
                                  d,
                                  style: TextStyle(
                                    color: Colors.grey,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 7,
                      mainAxisSpacing: 6,
                      crossAxisSpacing: 6,
                    ),
                    itemCount: leadingEmpty + daysInMonth,
                    itemBuilder: (ctx, idx) {
                      if (idx < leadingEmpty) {
                        return const SizedBox.shrink();
                      }
                      final int day = idx - leadingEmpty + 1;
                      final DateTime date = DateTime(year, month, day);
                      final bool isFuture = date.isAfter(todayOnly);
                      final bool isMarked = widget.appState.isGymDay(date);
                      final bool isToday = year == now.year &&
                          month == now.month &&
                          day == now.day;

                      return BouncingWidget(
                        pressedScale: 0.85,
                        onTap: isFuture
                            ? null
                            : () {
                                HapticFeedback.selectionClick();
                                widget.appState.toggleGymDay(date);
                              },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          curve: Curves.easeOutCubic,
                          decoration: BoxDecoration(
                            color: isMarked
                                ? liveAccent
                                : emptyCellBg.withValues(
                                    alpha: isFuture ? 0.03 : null,
                                  ),
                            borderRadius: BorderRadius.circular(10),
                            border: isToday && !isMarked
                                ? Border.all(color: liveAccent, width: 1.5)
                                : null,
                          ),
                          child: Center(
                            child: Text(
                              '$day',
                              style: TextStyle(
                                color: isMarked
                                    ? onAccent
                                    : (isFuture
                                        ? widget.subTextColor.withValues(alpha: 0.35)
                                        : widget.textColor),
                                fontSize: 13,
                                fontWeight:
                                    isMarked || isToday ? FontWeight.w800 : FontWeight.w500,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            actions: [
              BouncingWidget(
                onTap: () => Navigator.pop(dialogCtx),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Text(
                    'Done',
                    style: TextStyle(
                      color: widget.textColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final DateTime now = DateTime.now();
    final int currentYear = now.year;
    final Color accentColor = widget.appState.resolveGymDayColor(context);
    final Color onAccent = _contrastOn(accentColor);
    final int yearTotal = widget.appState.gymDayCountForYear(_selectedYear);
    final bool isTodayMarked = widget.appState.isTodayGymMarked;
    final String todayLabel = '${_monthFullNames[now.month - 1].substring(0, 3)} ${now.day}';
    final Color emptySquareColor = widget.isDark
        ? Colors.white.withValues(alpha: 0.13)
        : Colors.black.withValues(alpha: 0.08);
    final availableYears = widget.appState.availableGymYears;
    final int minYear = availableYears.isEmpty
        ? currentYear - 1
        : (availableYears.first < currentYear - 1
            ? availableYears.first
            : currentYear - 1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top utility strip with "change color" matching the screenshot
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Gym Attendance',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: widget.textColor,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Builder(
                builder: (colorBtnCtx) => BouncingWidget(
                  key: const Key('gym_change_color_btn'),
                  pressedScale: 0.90,
                  onTap: () => _showColorPickerDialog(colorBtnCtx),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'change color',
                        style: TextStyle(
                          color: widget.subTextColor,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: accentColor.withValues(alpha: 0.45),
                            width: 1.8,
                          ),
                        ),
                        padding: const EdgeInsets.all(3),
                        child: Container(
                          decoration: BoxDecoration(
                            color: accentColor,
                            shape: BoxShape.circle,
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

        // Main Year Heatmap Card
        RepaintBoundary(
          child: Container(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
            decoration: BoxDecoration(
              color: widget.cardColor,
              borderRadius: BorderRadius.circular(24),
              boxShadow: !widget.isDark && widget.isPremiumBlack
                  ? [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 12,
                      ),
                    ]
                  : const [],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Year Selector & Year Count Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_selectedYear > minYear)
                          BouncingWidget(
                            pressedScale: 0.82,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _selectedYear--);
                            },
                            child: Padding(
                              padding: const EdgeInsets.only(right: 6, top: 4, bottom: 4),
                              child: Icon(
                                Icons.chevron_left_rounded,
                                color: widget.subTextColor,
                                size: 22,
                              ),
                            ),
                          ),
                        Text(
                          '$_selectedYear',
                          style: TextStyle(
                            color: widget.textColor,
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(width: 4),
                        if (_selectedYear < currentYear)
                          BouncingWidget(
                            pressedScale: 0.82,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _selectedYear++);
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                              child: Icon(
                                Icons.chevron_right_rounded,
                                color: widget.subTextColor,
                                size: 22,
                              ),
                            ),
                          )
                        else
                          Icon(
                            Icons.chevron_right_rounded,
                            color: widget.subTextColor.withValues(alpha: 0.35),
                            size: 22,
                          ),
                      ],
                    ),
                    KeyedSubtree(
                      key: const Key('gym_year_total_text'),
                      child: CraftNumberPop(
                        text: '$yearTotal',
                        style: TextStyle(
                          color: accentColor,
                          fontSize: 32,
                          fontWeight: FontWeight.w900,
                          height: 1.0,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'One square per day. Lit on the days you trained.',
                  style: TextStyle(
                    color: widget.subTextColor,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 14),

                // Quick Mark / Remove Today Action Button
                CraftParticleBurst(
                  burstCount: _todayBurstCount,
                  accentColor: accentColor,
                  radius: 42,
                  child: BouncingWidget(
                    key: const Key('gym_mark_today_btn'),
                    pressedScale: 0.96,
                    onTap: () {
                      final bool marked = widget.appState.toggleTodayGymDay();
                      if (marked) {
                        HapticFeedback.mediumImpact();
                        setState(() {
                          _todayBurstCount++;
                          if (_selectedYear != currentYear) {
                            _selectedYear = currentYear;
                          }
                        });
                      } else {
                        HapticFeedback.selectionClick();
                      }
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                      decoration: BoxDecoration(
                        color: isTodayMarked
                            ? accentColor
                            : accentColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CraftStateSwap(
                            child: Icon(
                              isTodayMarked
                                  ? Icons.check_circle_rounded
                                  : Icons.add_circle_outline_rounded,
                              key: ValueKey('gym_card_ico_$isTodayMarked'),
                              size: 18,
                              color: isTodayMarked ? onAccent : accentColor,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: CraftStateSwap(
                              alignment: Alignment.center,
                              child: Text(
                                isTodayMarked
                                    ? 'Trained Today ($todayLabel) • Tap to Remove'
                                    : 'Went to Gym Today ($todayLabel)',
                                key: ValueKey('gym_card_lbl_${isTodayMarked}_$todayLabel'),
                                style: TextStyle(
                                  color: isTodayMarked ? onAccent : accentColor,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.bold,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 18),

                // 3 x 4 Monthly Heatmap Grid (JAN - DEC)
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 14,
                    childAspectRatio: 0.88,
                  ),
                  itemCount: 12,
                  itemBuilder: (ctx, index) {
                    final int month = index + 1;
                    final int monthCount =
                        widget.appState.gymDayCountForMonth(_selectedYear, month);
                    return Builder(
                      builder: (monthCtx) => BouncingWidget(
                        key: Key('gym_month_tile_${_selectedYear}_$month'),
                        pressedScale: 0.93,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          _showMonthDetailDialog(
                            year: _selectedYear,
                            month: month,
                            accentColor: accentColor,
                            anchorContext: monthCtx,
                          );
                        },
                        child: RepaintBoundary(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    _monthShortNames[index],
                                    style: TextStyle(
                                      color: widget.textColor.withValues(alpha: 0.85),
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                                  CraftNumberPop(
                                    text: '$monthCount',
                                    style: TextStyle(
                                      color: monthCount > 0
                                          ? accentColor
                                          : widget.subTextColor,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Expanded(
                                child: CustomPaint(
                                  painter: _MonthSquaresPainter(
                                    year: _selectedYear,
                                    month: month,
                                    now: now,
                                    gymDays: widget.appState.gymDays,
                                    accentColor: accentColor,
                                    emptyColor: emptySquareColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),

                const SizedBox(height: 10),
                Center(
                  child: Text(
                    'Tap any month to add or remove specific days',
                    style: TextStyle(
                      color: widget.subTextColor.withValues(alpha: 0.78),
                      fontSize: 11.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MonthSquaresPainter extends CustomPainter {
  final int year;
  final int month;
  final DateTime now;
  final Set<String> gymDays;
  final Color accentColor;
  final Color emptyColor;

  _MonthSquaresPainter({
    required this.year,
    required this.month,
    required this.now,
    required this.gymDays,
    required this.accentColor,
    required this.emptyColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final int daysInMonth = DateUtils.getDaysInMonth(year, month);
    final int leadingEmpty = DateTime(year, month, 1).weekday - 1;
    const int cols = 7;
    const double gap = 2.6;

    final double cellSize = ((size.width - gap * (cols - 1)) / cols)
        .clamp(4.0, (size.height - gap * 5) / 6.0);
    if (cellSize <= 0) return;

    final double radius = (cellSize * 0.24).clamp(1.5, 3.5);
    final Paint activePaint = Paint()..color = accentColor;
    final Paint inactivePaint = Paint()..color = emptyColor;
    final Paint todayRingPaint = Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final String prefix =
        '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-';

    for (int d = 1; d <= daysInMonth; d++) {
      final int slot = leadingEmpty + d - 1;
      final int col = slot % cols;
      final int row = slot ~/ cols;
      final double x = col * (cellSize + gap);
      final double y = row * (cellSize + gap);
      final RRect rrect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, cellSize, cellSize),
        Radius.circular(radius),
      );
      final String key = '$prefix${d.toString().padLeft(2, '0')}';
      final bool isMarked = gymDays.contains(key);
      canvas.drawRRect(rrect, isMarked ? activePaint : inactivePaint);

      if (!isMarked && year == now.year && month == now.month && d == now.day) {
        canvas.drawRRect(rrect.deflate(0.6), todayRingPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MonthSquaresPainter oldDelegate) {
    if (oldDelegate.year != year ||
        oldDelegate.month != month ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.emptyColor != emptyColor ||
        oldDelegate.now.year != now.year ||
        oldDelegate.now.month != now.month ||
        oldDelegate.now.day != now.day) {
      return true;
    }
    if (identical(oldDelegate.gymDays, gymDays)) return false;
    return oldDelegate.gymDays.length != gymDays.length ||
        !oldDelegate.gymDays.containsAll(gymDays);
  }
}
