import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fl_chart/fl_chart.dart';
import '../state/workout_state.dart';
import '../models/workout_models.dart';
import '../widgets/bouncing_widget.dart';

class MeasurementsPage extends StatefulWidget {
  final WorkoutState appState;
  final bool showBackButton;

  const MeasurementsPage({
    super.key,
    required this.appState,
    this.showBackButton = true,
  });

  @override
  State<MeasurementsPage> createState() => _MeasurementsPageState();
}

class _MeasurementsPageState extends State<MeasurementsPage> {

  void _showAddCategoryDialog(BuildContext context, bool isDark, bool useMaterialYou, ColorScheme scheme, Color dialogBg, Color textColor) {
    final nameController = TextEditingController();
    String selectedUnit = 'cm';
    
    final Color hintColor = useMaterialYou ? scheme.onSurfaceVariant : Colors.grey;
    final Color underlineColor = useMaterialYou ? scheme.outline : Colors.grey.shade600;

    showGeneralDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.7),
      barrierDismissible: true,
      barrierLabel: "Dismiss",
      transitionDuration: const Duration(milliseconds: 350),
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        return Transform.scale(
          scale: CurvedAnimation(parent: animation, curve: Curves.easeOutBack).value,
          child: FadeTransition(opacity: animation, child: child),
        );
      },
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: dialogBg,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: Text('New Measurement', style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameController,
                    style: TextStyle(color: textColor),
                    cursorColor: textColor,
                    autofocus: true,
                    decoration: InputDecoration(
                      hintText: 'e.g., Arm, Chest, Waist',
                      hintStyle: TextStyle(color: hintColor),
                      enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: underlineColor)),
                      focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: textColor)),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text('Unit: ', style: TextStyle(color: hintColor, fontSize: 14)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: <String>['cm', 'in', 'kg', 'lbs', '%'].map((unit) {
                            bool isSel = selectedUnit == unit;
                            return GestureDetector(
                              onTap: () => setDialogState(() => selectedUnit = unit),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeOutCubic,
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                                decoration: BoxDecoration(
                                  color: isSel 
                                    ? (useMaterialYou ? scheme.primary : textColor) 
                                    : Colors.transparent,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: isSel ? Colors.transparent : underlineColor),
                                ),
                                child: Text(unit, style: TextStyle(
                                  color: isSel 
                                    ? (useMaterialYou ? scheme.onPrimary : (isDark ? Colors.black : Colors.white)) 
                                    : textColor,
                                  fontSize: 13, fontWeight: FontWeight.w600,
                                )),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: Text('Cancel', style: TextStyle(color: hintColor)),
                ),
                TextButton(
                  onPressed: () {
                    if (nameController.text.trim().isNotEmpty) {
                      widget.appState.addMeasurementCategory(nameController.text.trim(), unit: selectedUnit);
                    }
                    Navigator.pop(dialogContext);
                  },
                  child: Text('Add', style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
                ),
              ],
            );
          },
        );
      },
    ).then((_) {
      Future.delayed(const Duration(milliseconds: 400), () {
        nameController.dispose();
      });
    });
  }

  void _showRecordDialog(BuildContext context, MeasurementCategory category, bool isDark, bool useMaterialYou, ColorScheme scheme, Color dialogBg, Color textColor) {
    final valueController = TextEditingController();
    final Color hintColor = useMaterialYou ? scheme.onSurfaceVariant : Colors.grey;
    final Color underlineColor = useMaterialYou ? scheme.outline : Colors.grey.shade600;

    showGeneralDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.7),
      barrierDismissible: true,
      barrierLabel: "Dismiss",
      transitionDuration: const Duration(milliseconds: 350),
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        return Transform.scale(
          scale: CurvedAnimation(parent: animation, curve: Curves.easeOutBack).value,
          child: FadeTransition(opacity: animation, child: child),
        );
      },
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        return AlertDialog(
          backgroundColor: dialogBg,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text('Record ${category.name}', style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
          content: TextField(
            controller: valueController,
            style: TextStyle(color: textColor, fontSize: 20, fontWeight: FontWeight.bold),
            cursorColor: textColor,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))],
            autofocus: true,
            decoration: InputDecoration(
              labelText: 'Value',
              labelStyle: TextStyle(color: hintColor),
              suffixText: category.unit,
              suffixStyle: TextStyle(color: hintColor),
              enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: underlineColor)),
              focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: textColor, width: 2)),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text('Cancel', style: TextStyle(color: hintColor)),
            ),
            TextButton(
              onPressed: () {
                double? value = double.tryParse(valueController.text.trim());
                if (value != null) {
                  widget.appState.addMeasurementRecord(category.name, value);
                }
                Navigator.pop(dialogContext);
              },
              child: Text('Save', style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    ).then((_) {
      Future.delayed(const Duration(milliseconds: 400), () {
        valueController.dispose();
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, child) {
        final bool isDark = widget.appState.isDarkMode;
        final bool useMaterialYou = widget.appState.useMaterialYou;
        final ColorScheme scheme = Theme.of(context).colorScheme;

        final bool isPremiumBlack = !useMaterialYou && widget.appState.themePresetId == 'default_black';

        final Color bgColor = isPremiumBlack ? (isDark ? Colors.black : const Color(0xFFF2F2F7)) : scheme.surface;
        final Color textColor = isPremiumBlack ? (isDark ? Colors.white : Colors.black) : scheme.onSurface;
        final Color primaryColor = isPremiumBlack ? (isDark ? Colors.white : Colors.black) : scheme.primary;
        final Color invertedColor = isPremiumBlack ? (isDark ? Colors.black : Colors.white) : scheme.onPrimary;
        final Color cardColor = isPremiumBlack ? (isDark ? const Color(0xFF141414) : Colors.white) : scheme.surfaceContainer;
        final Color frostedBg = isPremiumBlack ? (isDark ? Colors.black.withValues(alpha: 0.4) : Colors.white.withValues(alpha: 0.6)) : scheme.surface.withValues(alpha: 0.6);
        final Color dialogBg = isPremiumBlack ? (isDark ? const Color(0xFF121212) : Colors.white) : scheme.surfaceContainerHigh;
        final Color subTextColor = isPremiumBlack ? (isDark ? Colors.grey : Colors.grey.shade600) : scheme.onSurfaceVariant;

        final double topPadding = MediaQuery.of(context).padding.top + 108.0;
        final categories = widget.appState.measurementCategories;
        
        final List<String> monthNames = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];

        return Scaffold(
          backgroundColor: bgColor,
          floatingActionButton: Padding(
            padding: EdgeInsets.only(bottom: widget.showBackButton ? 0 : 74),
            child: BouncingWidget(
              onTap: () => _showAddCategoryDialog(context, isDark, useMaterialYou, scheme, dialogBg, textColor),
              child: Container(
                width: 60, height: 60,
                decoration: BoxDecoration(
                  color: primaryColor,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 10, offset: const Offset(0, 5))],
                ),
                child: Icon(Icons.add, color: invertedColor, size: 30),
              ),
            ),
          ),
          body: Stack(
            children: [
              Positioned.fill(
                child: categories.isEmpty
                  ? Padding(
                      padding: EdgeInsets.only(top: topPadding + 40),
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.straighten, color: subTextColor, size: 48),
                            const SizedBox(height: 12),
                            Text('No measurements yet', style: TextStyle(color: subTextColor, fontSize: 16)),
                            const SizedBox(height: 4),
                            Text("Tap '+' to add a body measurement", style: TextStyle(color: subTextColor.withValues(alpha: 0.7), fontSize: 14)),
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      physics: const BouncingScrollPhysics(),
                      padding: EdgeInsets.only(top: topPadding, bottom: widget.showBackButton ? 100 : 180, left: 20, right: 20),
                      itemCount: categories.length,
                      itemBuilder: (context, index) {
                        final category = categories[index];
                        final records = widget.appState.measurementHistory[category.name] ?? [];
                        
                        String latestValue = '--';
                        String changeText = '';
                        if (records.isNotEmpty) {
                          latestValue = '${records.last.value} ${category.unit}';
                          if (records.length >= 2) {
                            double diff = records.last.value - records[records.length - 2].value;
                            String sign = diff >= 0 ? '+' : '';
                            changeText = '$sign${diff.toStringAsFixed(1)} ${category.unit}';
                          }
                        }

                        return Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: BoxDecoration(
                            color: cardColor,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: !isDark && !useMaterialYou ? [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)] : [],
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(category.name, style: TextStyle(color: textColor, fontSize: 18, fontWeight: FontWeight.bold)),
                                          const SizedBox(height: 4),
                                          Row(
                                            children: [
                                              Text(latestValue, style: TextStyle(color: subTextColor, fontSize: 14)),
                                              if (changeText.isNotEmpty) ...[
                                                const SizedBox(width: 8),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: changeText.startsWith('+') 
                                                      ? Colors.green.withValues(alpha: 0.15)
                                                      : Colors.redAccent.withValues(alpha: 0.15),
                                                    borderRadius: BorderRadius.circular(6),
                                                  ),
                                                  child: Text(changeText, style: TextStyle(
                                                    color: changeText.startsWith('+') ? Colors.green : Colors.redAccent,
                                                    fontSize: 12, fontWeight: FontWeight.w600,
                                                  )),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    Row(
                                      children: [
                                        BouncingWidget(
                                          onTap: () => _showRecordDialog(context, category, isDark, useMaterialYou, scheme, dialogBg, textColor),
                                          child: CircleAvatar(
                                            radius: 18,
                                            backgroundColor: primaryColor.withValues(alpha: 0.15),
                                            child: Icon(Icons.add, color: primaryColor, size: 20),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        BouncingWidget(
                                          onTap: () {
                                            HapticFeedback.mediumImpact();
                                            showGeneralDialog(
                                              context: context,
                                              barrierColor: Colors.black.withValues(alpha: 0.7),
                                              barrierDismissible: true,
                                              barrierLabel: "Dismiss",
                                              transitionDuration: const Duration(milliseconds: 350),
                                              transitionBuilder: (ctx, animation, secondaryAnimation, child) {
                                                return Transform.scale(
                                                  scale: CurvedAnimation(parent: animation, curve: Curves.easeOutBack).value,
                                                  child: FadeTransition(opacity: animation, child: child),
                                                );
                                              },
                                              pageBuilder: (dialogCtx, animation, secondaryAnimation) {
                                                return AlertDialog(
                                                  backgroundColor: dialogBg,
                                                  surfaceTintColor: Colors.transparent,
                                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                                  title: Text('Delete "${category.name}"?', style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
                                                  content: Text('This will remove the category and all its recorded history.', style: TextStyle(color: subTextColor)),
                                                  actions: [
                                                    TextButton(
                                                      onPressed: () => Navigator.pop(dialogCtx),
                                                      child: Text('Cancel', style: TextStyle(color: subTextColor)),
                                                    ),
                                                    TextButton(
                                                      onPressed: () {
                                                        widget.appState.deleteMeasurementCategory(category.name);
                                                        Navigator.pop(dialogCtx);
                                                      },
                                                      child: const Text('Delete', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
                                                    ),
                                                  ],
                                                );
                                              },
                                            );
                                          },
                                          child: CircleAvatar(
                                            radius: 18,
                                            backgroundColor: Colors.redAccent.withValues(alpha: 0.1),
                                            child: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 18),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                
                                // Mini chart
                                if (records.length >= 2) ...[
                                  const SizedBox(height: 16),
                                  SizedBox(
                                    height: 80,
                                    width: double.infinity,
                                    child: RepaintBoundary(
                                      child: LineChart(
                                        LineChartData(
                                          gridData: const FlGridData(show: false),
                                          titlesData: const FlTitlesData(show: false),
                                          borderData: FlBorderData(show: false),
                                          lineTouchData: LineTouchData(
                                            touchTooltipData: LineTouchTooltipData(
                                              getTooltipColor: (_) => isDark ? Colors.white : Colors.black,
                                              getTooltipItems: (touchedSpots) {
                                                return touchedSpots.map((spot) {
                                                  int idx = spot.x.toInt().clamp(0, records.length - 1);
                                                  MeasurementRecord rec = records[idx];
                                                  String dateStr = "${monthNames[rec.date.month - 1]} ${rec.date.day}";
                                                  return LineTooltipItem(
                                                    '${rec.value} ${category.unit}\n$dateStr',
                                                    TextStyle(color: isDark ? Colors.black : Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                                                  );
                                                }).toList();
                                              },
                                            ),
                                          ),
                                          lineBarsData: [
                                            LineChartBarData(
                                              spots: records.asMap().entries.map((e) => FlSpot(e.key.toDouble(), e.value.value)).toList(),
                                              isCurved: true,
                                              curveSmoothness: 0.2,
                                              color: primaryColor,
                                              barWidth: 2.5,
                                              isStrokeCapRound: true,
                                              dotData: FlDotData(
                                                show: records.length <= 15,
                                                getDotPainter: (spot, percent, barData, index) => FlDotCirclePainter(
                                                  radius: 3, color: primaryColor, strokeWidth: 1.5, strokeColor: cardColor,
                                                ),
                                              ),
                                              belowBarData: BarAreaData(show: true, color: primaryColor.withValues(alpha: 0.08)),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],

                                // Recent entries
                                if (records.isNotEmpty) ...[
                                  const SizedBox(height: 12),
                                  ...records.reversed.take(3).map((rec) {
                                    String dateStr = "${monthNames[rec.date.month - 1]} ${rec.date.day}, ${rec.date.year}";
                                    return Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text('${rec.value} ${category.unit}', style: TextStyle(color: textColor.withValues(alpha: 0.8), fontSize: 14)),
                                          Text(dateStr, style: TextStyle(color: subTextColor, fontSize: 12)),
                                        ],
                                      ),
                                    );
                                  }),
                                  if (records.length > 3)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 8),
                                      child: Text('${records.length - 3} more entries', style: TextStyle(color: subTextColor.withValues(alpha: 0.6), fontSize: 12)),
                                    ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
              ),

              // Header
              Positioned(
                top: 0, left: 0, right: 0,
                child: ClipRect(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 15.0, sigmaY: 15.0),
                    child: Container(
                      color: frostedBg,
                      padding: EdgeInsets.only(
                        top: MediaQuery.of(context).padding.top + 25,
                        left: 20, right: 20, bottom: 18,
                      ),
                      child: SizedBox(
                        height: 44,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            if (widget.showBackButton) ...[
                              BouncingWidget(
                                onTap: () => Navigator.pop(context),
                                child: CircleAvatar(
                                  radius: 20,
                                  backgroundColor: useMaterialYou ? scheme.surfaceContainerHigh : (isDark ? const Color(0xFF1C1C1E) : Colors.white),
                                  child: Icon(Icons.arrow_back_ios_new, color: textColor, size: 18),
                                ),
                              ),
                              const SizedBox(width: 15),
                            ],
                            Expanded(
                              child: Text(
                                'Body Measurements',
                                style: TextStyle(
                                  color: textColor,
                                  fontSize: 28,
                                  fontWeight: FontWeight.bold,
                                  height: 1.0,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
