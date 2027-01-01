import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart'; 
import 'package:flutter/cupertino.dart'; 
import 'package:flutter/services.dart'; 
import 'package:image_picker/image_picker.dart';
import 'package:image_cropper/image_cropper.dart'; 
import 'package:shared_preferences/shared_preferences.dart'; 
import '../state/workout_state.dart';
import '../models/workout_models.dart';
import '../widgets/anchored_popup.dart';
import '../widgets/bouncing_widget.dart';
import '../widgets/profile_avatar_button.dart';
import '../widgets/frosted_surface.dart';
import '../widgets/high_craft_transitions.dart';
import 'workout_page.dart';
import 'ai_workout_agent_sheet.dart';

class HomePage extends StatefulWidget {
  final WorkoutState appState;

  const HomePage({super.key, required this.appState});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final ValueNotifier<String?> _selectedDayIdNotifier = ValueNotifier(null);
  OverlayEntry? _menuOverlayEntry; 
  Offset _menuPosition = Offset.zero;
  Offset? _globalPointerPosition; 

  final GlobalKey _headerKey = GlobalKey();
  double _headerHeight = 350.0;
  bool _headerMeasureScheduled = false;
  int _gymBurstCount = 0;
  int _selectedWeekday = DateTime.now().weekday;
  int _calendarSortAnimTick = 0;

  final ScrollController _listScrollController = ScrollController();

  List<WorkoutDay> _computeDisplayDays(List<WorkoutDay> rawDays) {
    if (!widget.appState.calendarSortEnabled || rawDays.length <= 1) {
      return rawDays;
    }
    final List<WorkoutDay> matching = [];
    final List<WorkoutDay> pinnedOther = [];
    final List<WorkoutDay> rest = [];
    for (final d in rawDays) {
      if (d.scheduledDays.contains(_selectedWeekday)) {
        matching.add(d);
      } else if (d.isPinned) {
        pinnedOther.add(d);
      } else {
        rest.add(d);
      }
    }
    return [...matching, ...pinnedOther, ...rest];
  }

  void _onCalendarDaySelected(int weekday) {
    if (_selectedWeekday == weekday && _calendarSortAnimTick > 0) return;
    setState(() {
      _selectedWeekday = weekday;
      _calendarSortAnimTick++;
    });
    if (widget.appState.calendarSortEnabled && _listScrollController.hasClients) {
      _listScrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _scheduleHeaderMeasurement() {
    if (_headerMeasureScheduled) return;
    _headerMeasureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _headerMeasureScheduled = false;
      if (!mounted) return;
      final RenderBox? box =
          _headerKey.currentContext?.findRenderObject() as RenderBox?;
      if (box != null && box.hasSize && (box.size.height - _headerHeight).abs() > 0.5) {
        setState(() {
          _headerHeight = box.size.height;
        });
      }
    });
  }

  @override
  void dispose() {
    _closeMenu();
    _listScrollController.dispose();
    _selectedDayIdNotifier.dispose();
    super.dispose();
  }

  void _closeMenu() {
    if (_selectedDayIdNotifier.value != null) {
      _selectedDayIdNotifier.value = null;
    }
    if (_menuOverlayEntry != null && _menuOverlayEntry!.mounted) {
      _menuOverlayEntry!.remove();
    }
    _menuOverlayEntry = null;
  }

  void _openMenu(String id, Offset position) {
    if (_menuOverlayEntry != null && _menuOverlayEntry!.mounted) {
      _menuOverlayEntry!.remove();
      _menuOverlayEntry = null;
    }
    
    _menuPosition = position;
    _selectedDayIdNotifier.value = id;

    _menuOverlayEntry = OverlayEntry(
      builder: (overlayContext) {
        final dayMatches = widget.appState.days.where((day) => day.id == id);
        if (dayMatches.isEmpty) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _closeMenu();
          });
          return const SizedBox.shrink();
        }
        final d = dayMatches.first;
        
        bool hasImage = d.imagePath != null && d.imagePath!.isNotEmpty;
        final bool isDark = widget.appState.isDarkMode;
        final bool useMaterialYou = widget.appState.useMaterialYou;
        final ColorScheme scheme = Theme.of(overlayContext).colorScheme;

        final Color textColor = useMaterialYou ? scheme.onSurface : (isDark ? Colors.white : Colors.black);
        final Color dialogBg = useMaterialYou ? scheme.surfaceContainerHigh : (isDark ? const Color(0xFF121212) : Colors.white);

        return Material(
          type: MaterialType.transparency,
          child: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: _closeMenu,
                  onPanStart: (_) => _closeMenu(),
                  child: Container(color: Colors.transparent),
                ),
              ),
              _DayFloatingMenu(
                position: _menuPosition,
                isPinned: d.isPinned,
                hasImage: hasImage,
                isDark: isDark,
                useMaterialYou: useMaterialYou,
                frostedEnabled: widget.appState.frostedBlurEnabled,
                blurIntensity: widget.appState.blurIntensity,
                textColor: textColor,
                onRename: () {
                  final Size size = MediaQuery.sizeOf(overlayContext);
                  final Alignment align = size.width > 0 && size.height > 0
                      ? Alignment(
                          ((_menuPosition.dx / size.width) * 2.0 - 1.0).clamp(-1.0, 1.0),
                          ((_menuPosition.dy / size.height) * 2.0 - 1.0).clamp(-1.0, 1.0),
                        )
                      : Alignment.center;
                  _closeMenu();
                  if (!mounted) return;
                  _showRenameDialog(context, d, isDark, dialogBg, textColor, alignment: align);
                },
                onNewWeightRecord: () {
                  final Size size = MediaQuery.sizeOf(overlayContext);
                  final Alignment align = size.width > 0 && size.height > 0
                      ? Alignment(
                          ((_menuPosition.dx / size.width) * 2.0 - 1.0).clamp(-1.0, 1.0),
                          ((_menuPosition.dy / size.height) * 2.0 - 1.0).clamp(-1.0, 1.0),
                        )
                      : Alignment.center;
                  _closeMenu();
                  if (!mounted) return;
                  _showQuickWeightRecordDialog(context, d, alignment: align);
                },
                onAddPicture: () {
                  _closeMenu();
                  _pickAndCropImage(d, isDark);
                },
                onChangePicture: () {
                  _closeMenu();
                  _pickAndCropImage(d, isDark);
                },
                onEditPicture: () {
                  _closeMenu();
                  _editExistingImage(d, isDark);
                },
                onRemovePicture: () {
                  _closeMenu();
                  _removeImage(d);
                },
                onPin: () {
                  _closeMenu();
                  widget.appState.togglePinDay(d.id);
                },
                onRemove: () {
                  _closeMenu();
                  widget.appState.deleteDay(id);
                },
              ),
            ],
          ),
        );
      }
    );
    Overlay.of(context).insert(_menuOverlayEntry!);
  }

  Future<void> _pickAndCropImage(WorkoutDay day, bool isDark) async {
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(source: ImageSource.gallery);
      if (!mounted || image == null) return;
      await _cropImage(day, image.path, isDark);
    } catch (_) {}
  }

  Future<void> _cropImage(WorkoutDay day, String sourcePath, bool isDark) async {
    try {
      final croppedFile = await ImageCropper().cropImage(
        sourcePath: sourcePath,
        aspectRatio: const CropAspectRatio(ratioX: 16, ratioY: 10),
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: 'Position Picture',
            toolbarColor: isDark ? const Color(0xFF121212) : Colors.white,
            toolbarWidgetColor: isDark ? Colors.white : Colors.black,
            initAspectRatio: CropAspectRatioPreset.ratio16x9,
            lockAspectRatio: false,
          ),
        ],
      );

      if (!mounted) return;
      if (croppedFile != null) {
        widget.appState.updateDayImage(day.id, croppedFile.path);
      }
    } catch (_) {}
  }

  void _editExistingImage(WorkoutDay day, bool isDark) {
    if (day.imagePath != null && day.imagePath!.isNotEmpty) {
      _cropImage(day, day.imagePath!, isDark);
    }
  }

  void _showQuickWeightRecordDialog(
    BuildContext context,
    WorkoutDay day, {
    Alignment alignment = Alignment.center,
  }) {
    final List<String> exercises = day.workouts
        .where((w) => !w.isDivider && w.name.trim().isNotEmpty)
        .map((w) => w.name.trim())
        .toSet()
        .toList();
    showAnchoredGeneralDialog<void>(
      context: context,
      alignment: alignment,
      builder: (_) => _QuickWeightRecordDialog(
        appState: widget.appState,
        dayName: day.name,
        exercises: exercises,
      ),
    );
  }

  void _removeImage(WorkoutDay day) {
    widget.appState.updateDayImage(day.id, null);
  }

  void _showAddDayDialog(
    BuildContext context,
    bool isDark,
    Color dialogBg,
    Color textColor, {
    BuildContext? anchorContext,
  }) {
    showAnchoredTextPrompt(
      context: context,
      anchorContext: anchorContext,
      title: 'New Workout Day',
      hint: 'e.g., Pull Day, Leg Day',
      confirmLabel: 'Create',
      dialogBg: dialogBg,
      textColor: textColor,
      hintColor: Colors.grey,
      underlineColor: Colors.grey.shade600,
      onConfirm: (name) => widget.appState.addDay(name),
    );
  }

  void _showRenameDialog(
    BuildContext context,
    WorkoutDay day,
    bool isDark,
    Color dialogBg,
    Color textColor, {
    Alignment? alignment,
  }) {
    showAnchoredTextPrompt(
      context: context,
      alignment: alignment,
      title: 'Rename Day',
      hint: 'Day Name',
      initialValue: day.name,
      dialogBg: dialogBg,
      textColor: textColor,
      hintColor: Colors.grey,
      underlineColor: Colors.grey.shade600,
      onConfirm: (name) => widget.appState.renameDay(day.id, name),
    );
  }

  void _showEditQuoteDialog(
    BuildContext context,
    Color dialogBg,
    Color textColor,
    Color schemePrimary, {
    BuildContext? anchorContext,
  }) {
    showAnchoredTextPrompt(
      context: context,
      anchorContext: anchorContext,
      title: 'Motivational Quote',
      hint: 'Enter your quote here...',
      initialValue: widget.appState.customQuote,
      multiline: true,
      focusedBorderColor: schemePrimary,
      dialogBg: dialogBg,
      textColor: textColor,
      hintColor: Colors.grey,
      underlineColor: Colors.grey.shade600,
      onConfirm: (quote) => widget.appState.updateCustomQuote(quote),
    );
  }

  Widget _buildQuoteWidget(ColorScheme scheme, Color dialogBg, Color textColor, bool isDark, bool isPremiumBlack) {
    final Color quoteFill = isPremiumBlack
        ? (isDark ? const Color(0xFF141414) : Colors.white)
        : scheme.primary.withValues(alpha: 0.12);
    final Color quoteText = isPremiumBlack ? textColor : scheme.primary;

    return Builder(
      builder: (quoteCtx) {
        return BouncingWidget(
          onTap: () => _showEditQuoteDialog(
            context,
            dialogBg,
            textColor,
            quoteText,
            anchorContext: quoteCtx,
          ),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
            decoration: BoxDecoration(
              color: quoteFill,
              borderRadius: BorderRadius.circular(18),
              boxShadow: !isDark && isPremiumBlack
                  ? [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)]
                  : [],
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, anim) {
                return FadeTransition(
                  opacity: anim,
                  child: ScaleTransition(
                    scale: Tween<double>(begin: 0.96, end: 1.0).animate(anim),
                    child: child,
                  ),
                );
              },
              child: Text(
                '"${widget.appState.customQuote}"',
                key: ValueKey(widget.appState.customQuote),
                style: TextStyle(
                  color: quoteText,
                  fontStyle: FontStyle.italic,
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        );
      },
    );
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
        final Color dialogBg = isPremiumBlack ? (isDark ? const Color(0xFF121212) : Colors.white) : scheme.surfaceContainerHigh;
        final Color borderColor = isPremiumBlack ? (isDark ? Colors.white24 : Colors.black12) : scheme.outlineVariant;

        final rawDays = widget.appState.days;
        final days = _computeDisplayDays(rawDays);
        _scheduleHeaderMeasurement();

        return Scaffold(
          backgroundColor: bgColor,
          
          floatingActionButton: Padding(
            padding: const EdgeInsets.only(bottom: 74),
            child: Builder(
              builder: (fabCtx) {
                return BouncyPlusFab(
                  key: const Key('home_add_fab'),
                  backgroundColor: primaryColor,
                  iconColor: invertedColor,
                  onTap: () => _showAddDayDialog(
                    context,
                    isDark,
                    dialogBg,
                    textColor,
                    anchorContext: fabCtx,
                  ),
                );
              },
            ),
          ),
          
          body: Stack(
            children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: GestureDetector(
                  onTap: _closeMenu,
                  behavior: HitTestBehavior.translucent,
                  child: Listener(
                    onPointerDown: (e) => _globalPointerPosition = e.position,
                    onPointerMove: (e) {
                      if (_globalPointerPosition != null && _selectedDayIdNotifier.value != null) {
                        if ((e.position - _globalPointerPosition!).distance > 15) {
                          _closeMenu();
                        }
                      }
                    },
                    child: days.isEmpty 
                      ? Padding(
                          padding: EdgeInsets.only(top: _headerHeight + 28, left: 24, right: 24),
                          child: Align(
                            alignment: Alignment.topCenter,
                            child: Builder(
                              builder: (emptyCtx) => BouncingWidget(
                                pressedScale: 0.92,
                                releaseOvershoot: 1.07,
                                onTap: () => _showAddDayDialog(
                                  context,
                                  isDark,
                                  dialogBg,
                                  textColor,
                                  anchorContext: emptyCtx,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                                  decoration: BoxDecoration(
                                    color: primaryColor.withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  child: const Text(
                                    "Tap '+' to create your first workout day",
                                    style: TextStyle(color: Colors.grey, fontWeight: FontWeight.w500),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        )
                      // THE FIX: Stripped out the annoying auto-scroll listener entirely, leaving only native physics!
                      : ReorderableListView.builder(
                          scrollController: _listScrollController,
                          padding: EdgeInsets.only(
                            top: _headerHeight + 12.0, 
                            bottom: days.length <= 2 ? 110.0 : 190.0, 
                            left: 20, 
                            right: 20
                          ),
                          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                          cacheExtent: 600,
                          buildDefaultDragHandles: false,
                          clipBehavior: Clip.none, 
                          proxyDecorator: (Widget child, int index, Animation<double> animation) {
                            return Material(type: MaterialType.transparency, elevation: 0, color: Colors.transparent, child: child);
                          },
                          itemCount: days.length,
                          onReorderStart: (index) {
                            HapticFeedback.selectionClick();
                            Future.microtask(() {
                              if (!context.mounted) return;
                              if (_menuOverlayEntry != null && _menuOverlayEntry!.mounted) {
                                _menuOverlayEntry!.remove();
                                Overlay.of(context).insert(_menuOverlayEntry!);
                              }
                            });
                          },
                          onReorder: (oldIndex, newIndex) {
                            _closeMenu();
                            if (oldIndex < 0 || oldIndex >= days.length) return;
                            final int clampedNew = newIndex.clamp(0, days.length);
                            final movedId = days[oldIndex].id;
                            final int realOld =
                                rawDays.indexWhere((d) => d.id == movedId);
                            int realNew = rawDays.length;
                            if (clampedNew < days.length) {
                              final targetId = days[clampedNew].id;
                              realNew =
                                  rawDays.indexWhere((d) => d.id == targetId);
                            }
                            if (realOld >= 0) {
                              widget.appState.reorderDays(realOld, realNew);
                            }
                          },
                          itemBuilder: (context, index) {
                            final day = days[index];
                            final bool isScheduledForSelected =
                                widget.appState.calendarSortEnabled &&
                                    day.scheduledDays.contains(_selectedWeekday);
                            return Padding(
                              key: ValueKey(day.id),
                              padding: const EdgeInsets.only(bottom: 20.0),
                              child: RepaintBoundary(
                                child: TweenAnimationBuilder<double>(
                                  key: ValueKey(
                                    'cal_anim_${day.id}_${isScheduledForSelected ? _calendarSortAnimTick : 0}',
                                  ),
                                  tween: Tween<double>(
                                    begin: isScheduledForSelected && _calendarSortAnimTick > 0
                                        ? 0.0
                                        : 1.0,
                                    end: 1.0,
                                  ),
                                  duration: const Duration(milliseconds: 360),
                                  curve: Curves.easeOutCubic,
                                  builder: (context, t, child) {
                                    return Transform.translate(
                                      offset: Offset(0, (1.0 - t) * 18.0),
                                      child: Opacity(
                                        opacity: 0.7 + 0.3 * t,
                                        child: child,
                                      ),
                                    );
                                  },
                                  child: Builder(
                                    builder: (dayCardCtx) {
                                      return _DayCard(
                                        day: day,
                                        index: index,
                                        selectedIdNotifier: _selectedDayIdNotifier,
                                        isDark: isDark,
                                        useMaterialYou: useMaterialYou,
                                        textColor: textColor,
                                        onTap: () {
                                          _closeMenu();
                                          Navigator.push(
                                            context,
                                            buildSlidePageRoute(
                                              builder: (context) => WorkoutPage(appState: widget.appState, dayId: day.id),
                                            ),
                                          );
                                        },
                                        onOpenMenu: (pos) => _openMenu(day.id, pos),
                                        onCloseMenu: _closeMenu,
                                      );
                                    },
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                  ),
                ),
                ),
              ),

              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: AppFrostedSurface(
                  key: _headerKey,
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
                    top: MediaQuery.of(context).padding.top + 25,
                    left: 20,
                    right: 20,
                    bottom: 20,
                  ),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    'My Workouts',
                                    key: const Key('home_header_title'),
                                    style: TextStyle(
                                      fontFamily: 'WorkoutFont',
                                      fontSize: 34,
                                      color: textColor,
                                      height: 1.0,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 15),
                                if (widget.appState.aiAgentEnabled) ...[
                                  BouncingWidget(
                                    onTap: () {
                                      FocusManager.instance.primaryFocus?.unfocus();
                                      Navigator.push(
                                        context,
                                        buildSlidePageRoute(
                                          builder: (_) => AiWorkoutAgentPage(
                                            appState: widget.appState,
                                          ),
                                        ),
                                      );
                                    },
                                    child: SizedBox(
                                      width: 44,
                                      height: 44,
                                      child: Icon(
                                        Icons.auto_awesome_rounded,
                                        color: textColor,
                                        size: 22,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                ],
                                ProfileAvatarButton(
                                  appState: widget.appState,
                                  textColor: textColor,
                                  borderColor: borderColor,
                                ),
                              ],
                            ),
                            const SizedBox(height: 25),
                            
                            ...widget.appState.homeWidgetOrder.map((widgetName) {
                              if (widgetName == 'quote' && widget.appState.showQuote) {
                                return Padding(
                                  key: const ValueKey('home_widget_quote'),
                                  padding: const EdgeInsets.only(bottom: 20),
                                  child: _buildQuoteWidget(scheme, dialogBg, textColor, isDark, isPremiumBlack),
                                );
                              } else if (widgetName == 'calendar' && widget.appState.showCalendar) {
                                return Padding(
                                  key: const ValueKey('home_widget_calendar'),
                                  padding: const EdgeInsets.only(bottom: 13),
                                  child: _HomeCalendarWidget(
                                    isDark: isDark,
                                    useMaterialYou: useMaterialYou,
                                    scheme: scheme,
                                    primaryColor: primaryColor,
                                    invertedColor: invertedColor,
                                    textColor: textColor,
                                    onDaySelected: _onCalendarDaySelected,
                                  ),
                                );
                              } else if (widgetName == 'timer' && widget.appState.showTimer) {
                                return Padding(
                                  key: const ValueKey('home_widget_timer'),
                                  padding: const EdgeInsets.only(bottom: 20),
                                  child: _WorkoutTimerWidget(
                                    isDark: isDark,
                                    useMaterialYou: useMaterialYou,
                                    scheme: scheme,
                                    textColor: textColor,
                                    primaryColor: primaryColor,
                                    invertedColor: invertedColor,
                                  ),
                                );
                              }
                              return const SizedBox.shrink();
                            }),
                            
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: BouncingWidget(
                                    pressedScale: 0.94,
                                    releaseOvershoot: 1.07,
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      if (_listScrollController.hasClients && _listScrollController.offset > 4) {
                                        _listScrollController.animateTo(
                                          0.0,
                                          duration: const Duration(milliseconds: 300),
                                          curve: Curves.easeOutCubic,
                                        );
                                      }
                                    },
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment: CrossAxisAlignment.center,
                                      children: [
                                        Flexible(
                                          child: Text(
                                            'My Schedule',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: textColor,
                                              fontSize: 20,
                                              fontWeight: FontWeight.bold,
                                              letterSpacing: -0.2,
                                            ),
                                          ),
                                        ),
                                        if (days.isNotEmpty) ...[
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: primaryColor.withValues(alpha: 0.14),
                                              borderRadius: BorderRadius.circular(10),
                                            ),
                                            child: CraftNumberPop(
                                              text: '${days.length}',
                                              style: TextStyle(
                                                color: primaryColor,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ],
                                        const SizedBox(width: 4),
                                        CraftChevronNudge(
                                          pressed: false,
                                          icon: Icons.chevron_right_rounded,
                                          size: 20,
                                          color: textColor.withValues(alpha: 0.55),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Builder(
                                  builder: (context) {
                                    final bool gymMarked = widget.appState.isTodayGymMarked;
                                    final Color gymColor = widget.appState.resolveGymDayColor(context);
                                    final Color onGymColor = gymColor.computeLuminance() > 0.52
                                        ? Colors.black
                                        : Colors.white;
                                    return CraftParticleBurst(
                                      burstCount: _gymBurstCount,
                                      accentColor: gymColor,
                                      radius: 30,
                                      child: BouncingWidget(
                                        key: const Key('home_mark_gym_today_btn'),
                                        pressedScale: 0.88,
                                        releaseOvershoot: 1.12,
                                        onTap: () {
                                          final bool marked = widget.appState.toggleTodayGymDay();
                                          if (marked) {
                                            HapticFeedback.mediumImpact();
                                            setState(() => _gymBurstCount++);
                                          } else {
                                            HapticFeedback.selectionClick();
                                          }
                                        },
                                        child: AnimatedContainer(
                                          duration: const Duration(milliseconds: 200),
                                          curve: Curves.easeOutCubic,
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                          decoration: BoxDecoration(
                                            color: gymMarked
                                                ? gymColor
                                                : gymColor.withValues(alpha: 0.14),
                                            borderRadius: BorderRadius.circular(14),
                                          ),
                                          child: CraftStateSwap(
                                            alignment: Alignment.center,
                                            child: Text(
                                              gymMarked ? 'Gym ✓' : 'Gym Today',
                                              key: ValueKey('home_gym_lbl_$gymMarked'),
                                              style: TextStyle(
                                                color: gymMarked ? onGymColor : gymColor,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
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
}

// ---------------------------------------------------------
// ISOLATED CALENDAR WIDGET 
// ---------------------------------------------------------
class _HomeCalendarWidget extends StatefulWidget {
  final bool isDark;
  final bool useMaterialYou;
  final ColorScheme scheme;
  final Color primaryColor;
  final Color invertedColor;
  final Color textColor;
  final ValueChanged<int>? onDaySelected;

  const _HomeCalendarWidget({
    required this.isDark,
    required this.useMaterialYou,
    required this.scheme,
    required this.primaryColor,
    required this.invertedColor,
    required this.textColor,
    this.onDaySelected,
  });

  @override
  State<_HomeCalendarWidget> createState() => _HomeCalendarWidgetState();
}

class _HomeCalendarWidgetState extends State<_HomeCalendarWidget> {
  late ScrollController _calendarScrollController;
  double _lastHapticOffset = 1004.0;
  int? _focusedDayOffset;

  @override
  void initState() {
    super.initState();
    _calendarScrollController = ScrollController(initialScrollOffset: 1004.0);
  }

  @override
  void dispose() {
    _calendarScrollController.dispose();
    super.dispose();
  }

  String _getMonthName(int month) {
    const monthNames = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
    return monthNames[month - 1];
  }

  String _getDayName(int weekday) {
    const dayNames = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];
    return dayNames[weekday - 1];
  }

  @override
  Widget build(BuildContext context) {
    DateTime today = DateTime.now();
    String monthYear = "${_getMonthName(today.month)}, ${today.year}";

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(monthYear, style: TextStyle(color: widget.textColor, fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 5),
        RepaintBoundary(
          child: SizedBox(
            height: 89,
            child: NotificationListener<ScrollUpdateNotification>(
              onNotification: (notification) {
                if ((notification.metrics.pixels - _lastHapticOffset).abs() > 40) {
                  HapticFeedback.selectionClick();
                  _lastHapticOffset = notification.metrics.pixels;
                }
                return false;
              },
              child: ListView.builder(
                controller: _calendarScrollController,
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 7),
                physics: const BouncingScrollPhysics(),
                itemCount: 30,
                itemBuilder: (context, index) {
                  DateTime date = today.add(Duration(days: index - 15));
                  bool isToday = date.day == today.day && date.month == today.month && date.year == today.year;
                  bool isFocused = _focusedDayOffset == index - 15;

                  final Color unselectedChipBg = widget.useMaterialYou
                      ? widget.scheme.surfaceContainerHigh
                      : (widget.isDark ? Colors.white.withValues(alpha: 0.12) : Colors.black.withValues(alpha: 0.05));

                  return BouncingWidget(
                    pressedScale: 0.85,
                    releaseOvershoot: 1.11,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _focusedDayOffset = index - 15);
                      widget.onDaySelected?.call(date.weekday);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      margin: const EdgeInsets.only(right: 12),
                      width: 60,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        color: isToday
                            ? widget.primaryColor
                            : (isFocused
                                ? widget.primaryColor.withValues(alpha: 0.16)
                                : unselectedChipBg),
                        border: (!isToday && isFocused)
                            ? Border.all(
                                color: widget.primaryColor.withValues(alpha: 0.45),
                                width: 1.0,
                              )
                            : null,
                        boxShadow: !widget.isDark && !isToday
                            ? [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 8)]
                            : [],
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            _getDayName(date.weekday),
                            style: TextStyle(
                              color: isToday
                                  ? widget.invertedColor
                                  : (isFocused
                                      ? widget.primaryColor
                                      : Colors.grey),
                              fontSize: 13,
                              fontWeight: isToday || isFocused
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${date.day}',
                            style: TextStyle(
                              color: isToday ? widget.invertedColor : widget.textColor,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------
// CUSTOM WORKOUT REST TIMER WIDGET
// ---------------------------------------------------------
class _WorkoutTimerWidget extends StatefulWidget {
  final bool isDark;
  final bool useMaterialYou;
  final ColorScheme scheme;
  final Color textColor;
  final Color primaryColor;
  final Color invertedColor;

  const _WorkoutTimerWidget({
    required this.isDark,
    required this.useMaterialYou,
    required this.scheme,
    required this.textColor,
    required this.primaryColor,
    required this.invertedColor,
  });

  @override
  State<_WorkoutTimerWidget> createState() => _WorkoutTimerWidgetState();
}

enum TimerState { stopped, running, paused, finished }

class _WorkoutTimerWidgetState extends State<_WorkoutTimerWidget> {
  TimerState _state = TimerState.stopped;
  int _durationSeconds = 40;
  int _remainingSeconds = 40;
  Timer? _timer;
  Timer? _saveDurationDebounce;
  late FixedExtentScrollController _pickerController;
  Color? _cachedPickerTextColor;
  List<Widget>? _cachedPickerChildren;

  DateTime _lastTapTime = DateTime.now();

  @override
  void initState() {
    super.initState();
    _pickerController = FixedExtentScrollController(initialItem: 7); 
    _loadSavedDuration();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _saveDurationDebounce?.cancel();
    _pickerController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedDuration() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final int savedSecs =
          (prefs.getInt('workout_timer_duration') ?? 40).clamp(5, 300);
      if (!mounted) return;
      setState(() {
        _durationSeconds = savedSecs;
        _remainingSeconds = savedSecs;
      });
      final int targetItem = ((savedSecs ~/ 5) - 1).clamp(0, 59);
      if (_pickerController.hasClients) {
        _pickerController.jumpToItem(targetItem);
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _pickerController.hasClients) {
            _pickerController.jumpToItem(targetItem);
          }
        });
      }
    } catch (_) {}
  }

  void _handleTap() {
    final now = DateTime.now();
    final isDoubleTap = now.difference(_lastTapTime).inMilliseconds < 300;
    _lastTapTime = now;

    if (isDoubleTap && _state != TimerState.stopped) {
      HapticFeedback.mediumImpact();
      _resetTimer();
    } else {
      HapticFeedback.lightImpact();
      if (_state == TimerState.stopped || _state == TimerState.paused) {
        _startTimer();
      } else if (_state == TimerState.running) {
        _pauseTimer();
      } else if (_state == TimerState.finished) {
        _resetTimer();
      }
    }
  }

  void _startTimer() {
    setState(() => _state = TimerState.running);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_remainingSeconds > 0) {
          _remainingSeconds--;
        } else {
          _state = TimerState.finished;
          _timer?.cancel();
          HapticFeedback.heavyImpact(); 
        }
      });
    });
  }

  void _pauseTimer() {
    _timer?.cancel();
    setState(() => _state = TimerState.paused);
  }

  void _resetTimer() {
    _timer?.cancel();
    setState(() {
      _state = TimerState.stopped;
      _remainingSeconds = _durationSeconds;
    });
  }

  @override
  Widget build(BuildContext context) {
    final Color trackColor = widget.useMaterialYou
        ? widget.scheme.surfaceContainerHigh
        : (widget.isDark ? Colors.white.withValues(alpha: 0.12) : Colors.black.withValues(alpha: 0.05));

    return SizedBox(
      height: 48, 
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          BouncingWidget(
            pressedScale: 0.80,
            releaseOvershoot: 1.15,
            onTap: _handleTap,
            onLongPress: () {
              if (_state != TimerState.stopped) {
                HapticFeedback.mediumImpact();
                _resetTimer();
              }
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _state == TimerState.running ? trackColor : widget.primaryColor,
                boxShadow: _state == TimerState.running
                    ? [
                        BoxShadow(
                          color: widget.primaryColor.withValues(alpha: 0.30),
                          blurRadius: 12,
                          spreadRadius: 2,
                        ),
                      ]
                    : [],
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 280),
                switchInCurve: Curves.easeOutBack,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) => ScaleTransition(
                  scale: animation,
                  child: RotationTransition(
                    turns: Tween<double>(begin: 0.90, end: 1.0).animate(animation),
                    child: child,
                  ),
                ),
                child: Icon(
                  _state == TimerState.running
                      ? Icons.pause_rounded
                      : _state == TimerState.finished
                          ? Icons.replay_rounded
                          : Icons.play_arrow_rounded,
                  key: ValueKey(_state),
                  color: _state == TimerState.running ? widget.textColor : widget.invertedColor,
                  size: 24,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),

          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                double targetSeconds = _remainingSeconds.toDouble();
                if (_state == TimerState.running && _remainingSeconds > 0) {
                  targetSeconds -= 1.0;
                }

                double fillPercentage = _durationSeconds == 0 ? 0 : 1.0 - (targetSeconds / _durationSeconds);
                if (_state == TimerState.stopped) fillPercentage = 0.0;

                return Container(
                  height: 24, 
                  decoration: BoxDecoration(
                    color: trackColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.centerLeft,
                  child: AnimatedContainer(
                    duration: Duration(milliseconds: _state == TimerState.running ? 1000 : 300),
                    curve: _state == TimerState.running ? Curves.linear : Curves.easeOutCubic,
                    width: constraints.maxWidth * fillPercentage,
                    height: 24,
                    decoration: BoxDecoration(
                      color: widget.primaryColor,
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 12),

          SizedBox(
            width: 60,
            height: 48,
            child: RepaintBoundary(
              child: IgnorePointer(
                ignoring: _state == TimerState.running,
                child: ShaderMask(
                  shaderCallback: (Rect bounds) {
                    return const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Colors.black, Colors.black, Colors.transparent],
                      stops: [0.0, 0.35, 0.65, 1.0],
                    ).createShader(bounds);
                  },
                  blendMode: BlendMode.dstIn,
                  child: CupertinoPicker(
                    scrollController: _pickerController,
                    itemExtent: 32,
                    diameterRatio: 1.2,
                    squeeze: 1.1,
                    selectionOverlay: const CupertinoPickerDefaultSelectionOverlay(background: Colors.transparent),
                    onSelectedItemChanged: (index) {
                      HapticFeedback.selectionClick();
                      final int newSecs = (index + 1) * 5;
                      setState(() {
                        _durationSeconds = newSecs;
                        _remainingSeconds = newSecs;
                        _state = TimerState.stopped;
                      });
                      _saveDurationDebounce?.cancel();
                      _saveDurationDebounce = Timer(const Duration(milliseconds: 300), () async {
                        try {
                          final prefs = await SharedPreferences.getInstance();
                          await prefs.setInt('workout_timer_duration', newSecs);
                        } catch (_) {}
                      });
                    },
                    children: (_cachedPickerTextColor == widget.textColor && _cachedPickerChildren != null)
                        ? _cachedPickerChildren!
                        : (_cachedPickerChildren = List<Widget>.generate(60, (index) {
                            _cachedPickerTextColor = widget.textColor;
                            final int secs = (index + 1) * 5;
                            return Center(
                              child: Text(
                                '${secs}s',
                                style: TextStyle(
                                  color: widget.textColor,
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            );
                          })),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------
// CUSTOM DAY CARD WIDGET
// ---------------------------------------------------------
class _DayCard extends StatefulWidget {
  final WorkoutDay day;
  final int index; 
  final ValueNotifier<String?> selectedIdNotifier; 
  final bool isDark;
  final bool useMaterialYou;
  final Color textColor;
  final VoidCallback onTap;
  final Function(Offset) onOpenMenu;
  final VoidCallback onCloseMenu;

  const _DayCard({
    required this.day,
    required this.index,
    required this.selectedIdNotifier,
    required this.isDark,
    required this.useMaterialYou,
    required this.textColor,
    required this.onTap,
    required this.onOpenMenu,
    required this.onCloseMenu,
  });

  @override
  State<_DayCard> createState() => _DayCardState();
}

class _DayCardState extends State<_DayCard> {
  bool _isPressed = false;
  Timer? _menuTimer;
  Offset _tapPosition = Offset.zero;
  Offset _localTapNormalized = Offset.zero;
  DateTime _downTime = DateTime.now();
  late bool _wasSelected;

  @override
  void initState() {
    super.initState();
    _wasSelected = widget.selectedIdNotifier.value == widget.day.id;
    widget.selectedIdNotifier.addListener(_onSelectionChanged);
  }

  @override
  void didUpdateWidget(covariant _DayCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.selectedIdNotifier, widget.selectedIdNotifier)) {
      oldWidget.selectedIdNotifier.removeListener(_onSelectionChanged);
      _wasSelected = widget.selectedIdNotifier.value == widget.day.id;
      widget.selectedIdNotifier.addListener(_onSelectionChanged);
    } else if (oldWidget.day.id != widget.day.id) {
      _wasSelected = widget.selectedIdNotifier.value == widget.day.id;
    }
  }

  @override
  void dispose() {
    widget.selectedIdNotifier.removeListener(_onSelectionChanged);
    _menuTimer?.cancel();
    super.dispose();
  }

  void _onSelectionChanged() {
    if (!mounted) return;
    final bool isSelected = widget.selectedIdNotifier.value == widget.day.id;
    if (isSelected != _wasSelected) {
      _wasSelected = isSelected;
      setState(() {});
    }
  }

  void _handlePointerDown(PointerDownEvent event) {
    widget.onCloseMenu();
    _tapPosition = event.position;
    final RenderBox? box = context.findRenderObject() as RenderBox?;
    if (box != null && box.hasSize && box.size.width > 0 && box.size.height > 0) {
      final Offset local = box.globalToLocal(event.position);
      _localTapNormalized = Offset(
        ((local.dx / box.size.width) * 2.0 - 1.0).clamp(-1.0, 1.0),
        ((local.dy / box.size.height) * 2.0 - 1.0).clamp(-1.0, 1.0),
      );
    } else {
      _localTapNormalized = Offset.zero;
    }
    _downTime = DateTime.now();
    setState(() => _isPressed = true);

    _menuTimer?.cancel();
    _menuTimer = Timer(const Duration(milliseconds: 300), () {
      if (_isPressed) {
        setState(() => _isPressed = false);
        widget.onOpenMenu(_tapPosition);
      }
    });
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if ((event.position - _tapPosition).distance > 15) {
      _menuTimer?.cancel();
      if (_isPressed) setState(() => _isPressed = false);
    }
  }

  void _handlePointerUp(PointerUpEvent event) {
    _menuTimer?.cancel();
    if (_isPressed) setState(() => _isPressed = false);

    final duration = DateTime.now().difference(_downTime).inMilliseconds;
    if (duration < 300 && (event.position - _tapPosition).distance < 15) {
      widget.onTap();
    }
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    _menuTimer?.cancel();
    if (_isPressed) setState(() => _isPressed = false);
  }

  @override
  Widget build(BuildContext context) {
    bool isSelected = widget.selectedIdNotifier.value == widget.day.id;
    double baseScale = _isPressed ? 0.935 : (isSelected ? 1.03 : 1.0);

    bool hasImage = widget.day.imagePath != null && widget.day.imagePath!.isNotEmpty;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    
    Color cardColor = widget.useMaterialYou ? scheme.surfaceContainer : (widget.isDark ? const Color(0xFF141414) : Colors.white);
    Color displayTextColor = hasImage ? Colors.white : widget.textColor; 

    final Matrix4 tiltMatrix = _isPressed
        ? (Matrix4.identity()
          ..setEntry(3, 2, 0.001)
          ..rotateX(-_localTapNormalized.dy * 0.032)
          ..rotateY(_localTapNormalized.dx * 0.032))
        : Matrix4.identity();

    return ReorderableDelayedDragStartListener(
      index: widget.index,
      child: Listener(
        onPointerDown: _handlePointerDown,
        onPointerMove: _handlePointerMove,
        onPointerUp: _handlePointerUp,
        onPointerCancel: _handlePointerCancel,
        behavior: HitTestBehavior.opaque,
        child: AnimatedScale(
          scale: baseScale,
          duration: Duration(milliseconds: _isPressed ? 75 : 220),
          curve: _isPressed ? Curves.easeOutCubic : Curves.easeOutBack,
          child: AnimatedContainer(
            duration: Duration(milliseconds: _isPressed ? 90 : 180),
            curve: Curves.easeOutCubic,
            transform: tiltMatrix,
            transformAlignment: Alignment.center,
            height: 180,
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(24),
              border: _isPressed || isSelected
                  ? Border.all(
                      color: (hasImage ? Colors.white : widget.textColor).withValues(alpha: 0.22),
                      width: 1.2,
                    )
                  : null,
              boxShadow: !widget.isDark && !widget.useMaterialYou
                  ? [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: _isPressed ? 0.02 : 0.05),
                        blurRadius: _isPressed ? 6 : 15,
                      ),
                    ]
                  : [],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (hasImage)
                    Image.file(
                      File(widget.day.imagePath!),
                      fit: BoxFit.cover,
                      cacheWidth: 720,
                      filterQuality: FilterQuality.medium,
                      gaplessPlayback: true,
                      colorBlendMode: BlendMode.darken,
                      color: Colors.black.withValues(alpha: 0.4),
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.day.name,
                          maxLines: 3, 
                          style: TextStyle(
                            color: displayTextColor, 
                            fontSize: 22, 
                            fontWeight: FontWeight.bold,
                            height: 1.15, 
                          ),
                        ),
                        if (widget.day.scheduledDays.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Icon(Icons.calendar_today, color: displayTextColor.withValues(alpha: 0.7), size: 12),
                              const SizedBox(width: 4),
                              Text(
                                widget.day.scheduledDays
                                    .where((d) => d >= 1 && d <= 7)
                                    .map((d) {
                                  const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
                                  return names[d - 1];
                                }).join(', '),
                                style: TextStyle(color: displayTextColor.withValues(alpha: 0.7), fontSize: 12, fontWeight: FontWeight.w500),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (widget.day.isPinned)
                    Positioned(
                      top: 20,
                      right: 22,
                      child: Icon(Icons.push_pin, color: displayTextColor.withValues(alpha: 0.8), size: 22),
                    ),
                  Positioned(
                    bottom: 22,
                    right: 22,
                    child: CraftChevronNudge(
                      pressed: _isPressed,
                      size: 16,
                      color: displayTextColor.withValues(alpha: _isPressed ? 0.72 : 0.28),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DayFloatingMenu extends StatelessWidget {
  final Offset position;
  final bool isPinned;
  final bool hasImage;
  final bool isDark;
  final bool useMaterialYou;
  final bool frostedEnabled;
  final double blurIntensity;
  final Color textColor;
  final VoidCallback onRename;
  final VoidCallback onNewWeightRecord;
  final VoidCallback onAddPicture;
  final VoidCallback onChangePicture;
  final VoidCallback onEditPicture;
  final VoidCallback onRemovePicture;
  final VoidCallback onPin;
  final VoidCallback onRemove;

  const _DayFloatingMenu({
    required this.position,
    required this.isPinned,
    required this.hasImage,
    required this.isDark,
    required this.useMaterialYou,
    this.frostedEnabled = false,
    this.blurIntensity = 0.55,
    required this.textColor,
    required this.onRename,
    required this.onNewWeightRecord,
    required this.onAddPicture,
    required this.onChangePicture,
    required this.onEditPicture,
    required this.onRemovePicture,
    required this.onPin,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final Size screenSize = MediaQuery.sizeOf(context);
    final screenWidth = screenSize.width;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    double menuHeight = hasImage ? 360.0 : 255.0;
    final double maxTop = math.max(80.0, screenSize.height - menuHeight - 20.0);
    final double maxLeft = math.max(15.0, screenWidth - 235.0);
    double topPos = (position.dy - menuHeight - 15).clamp(80.0, maxTop);
    double leftPos = (position.dx - 110).clamp(15.0, maxLeft);

    final Color menuBg = useMaterialYou ? scheme.surfaceContainer : (isDark ? const Color(0xFF1C1C1E) : Colors.white);
    final Color dividerColor = useMaterialYou ? scheme.outlineVariant : (isDark ? Colors.white.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.1));

    return Positioned(
      top: topPos,
      left: leftPos,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.0, end: 1.0),
        duration: const Duration(milliseconds: 230),
        curve: const Cubic(0.20, 1.12, 0.36, 1.0),
        builder: (context, value, child) {
          if (value >= 0.995) return child!;
          return Transform.scale(
            scale: 0.78 + (0.22 * value),
            alignment: Alignment.bottomCenter,
            child: child,
          );
        },
        child: AppFrostedSurface(
          enabled: frostedEnabled,
          intensity: blurIntensity,
          baseColor: menuBg,
          isDark: isDark,
          width: 220,
          borderRadius: BorderRadius.circular(18),
          border: frostedEnabled
              ? Border.all(
                  color: (isDark ? Colors.white : Colors.black).withValues(alpha: isDark ? 0.12 : 0.08),
                  width: 0.7,
                )
              : null,
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.6 : 0.15), blurRadius: 20, offset: const Offset(0, 10))],
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildMenuItem(Icons.edit_outlined, 'Rename', textColor, onRename),
              Divider(height: 1, color: dividerColor),
              _buildMenuItem(Icons.emoji_events_outlined, 'Weight record', textColor, onNewWeightRecord),
              Divider(height: 1, color: dividerColor),
              
              if (hasImage) ...[
                _buildMenuItem(Icons.image_outlined, 'Change picture', textColor, onChangePicture),
                Divider(height: 1, color: dividerColor),
                _buildMenuItem(Icons.crop, 'Crop & Position', textColor, onEditPicture),
                Divider(height: 1, color: dividerColor),
                _buildMenuItem(Icons.hide_image_outlined, 'Remove picture', textColor, onRemovePicture),
              ] else ...[
                _buildMenuItem(Icons.add_photo_alternate_outlined, 'Add picture', textColor, onAddPicture),
              ],
              
              Divider(height: 1, color: dividerColor),
              _buildMenuItem(Icons.push_pin_outlined, isPinned ? 'Unpin' : 'Pin to top', textColor, onPin),
              Divider(height: 1, color: dividerColor),
              _buildMenuItem(Icons.delete_outline, 'Delete', Colors.redAccent, onRemove),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMenuItem(IconData icon, String title, Color color, VoidCallback onTap) {
    return BouncingWidget(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 14),
            Text(title, style: TextStyle(color: color, fontSize: 16, fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}

class _QuickWeightRecordDialog extends StatefulWidget {
  final WorkoutState appState;
  final String dayName;
  final List<String> exercises;

  const _QuickWeightRecordDialog({
    required this.appState,
    required this.dayName,
    required this.exercises,
  });

  @override
  State<_QuickWeightRecordDialog> createState() =>
      _QuickWeightRecordDialogState();
}

class _QuickWeightRecordDialogState extends State<_QuickWeightRecordDialog> {
  final TextEditingController _customExerciseCtrl = TextEditingController();
  final TextEditingController _weightCtrl = TextEditingController();
  final TextEditingController _repsCtrl = TextEditingController(text: '1');
  final CraftErrorShakeController _shakeCtrl = CraftErrorShakeController();
  String? _selectedExercise;
  bool _useCustom = false;

  @override
  void initState() {
    super.initState();
    if (widget.exercises.isNotEmpty) {
      _selectedExercise = widget.exercises.first;
    } else {
      _useCustom = true;
    }
  }

  @override
  void dispose() {
    _shakeCtrl.dispose();
    _customExerciseCtrl.dispose();
    _weightCtrl.dispose();
    _repsCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, _) {
        final bool isDark = widget.appState.isDarkMode;
        final bool useMaterialYou = widget.appState.useMaterialYou;
        final ColorScheme scheme = Theme.of(context).colorScheme;
        final bool isPremiumBlack =
            !useMaterialYou && widget.appState.themePresetId == 'default_black';
        final Color dialogBg = isPremiumBlack
            ? (isDark ? const Color(0xFF141416) : Colors.white)
            : scheme.surfaceContainerHigh;
        final Color fieldBg = isPremiumBlack
            ? (isDark ? const Color(0xFF1E1E22) : const Color(0xFFF2F2F7))
            : scheme.surfaceContainerHighest;
        final Color textColor = isPremiumBlack
            ? (isDark ? Colors.white : Colors.black)
            : scheme.onSurface;
        final Color subTextColor = isPremiumBlack
            ? (isDark ? Colors.grey.shade400 : Colors.grey.shade600)
            : scheme.onSurfaceVariant;
        final Color accent = isPremiumBlack
            ? (isDark ? Colors.white : Colors.black)
            : scheme.primary;
        final Color onAccent = isPremiumBlack
            ? (isDark ? Colors.black : Colors.white)
            : scheme.onPrimary;
        final String unit = widget.appState.isKg ? 'kg' : 'lbs';

        return AlertDialog(
          backgroundColor: dialogBg,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: PopupStaggerItem(
            index: 0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'New Weight Record',
                  style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 19),
                ),
                const SizedBox(height: 2),
                Text(
                  widget.dayName,
                  style: TextStyle(color: subTextColor, fontSize: 12.5, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.exercises.isNotEmpty) ...[
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final ex in widget.exercises)
                        BouncingWidget(
                          onTap: () => setState(() {
                            _useCustom = false;
                            _selectedExercise = ex;
                          }),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                            decoration: BoxDecoration(
                              color: (!_useCustom && _selectedExercise == ex) ? accent : fieldBg,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              ex,
                              style: TextStyle(
                                color: (!_useCustom && _selectedExercise == ex)
                                    ? onAccent
                                    : textColor,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      BouncingWidget(
                        onTap: () => setState(() => _useCustom = true),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                          decoration: BoxDecoration(
                            color: _useCustom ? accent : fieldBg,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            'Other',
                            style: TextStyle(
                              color: _useCustom ? onAccent : textColor,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                if (_useCustom) ...[
                  TextField(
                    key: const Key('quick_pr_custom_exercise'),
                    controller: _customExerciseCtrl,
                    style: TextStyle(color: textColor, fontSize: 14.5),
                    cursorColor: accent,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: fieldBg,
                      hintText: 'Exercise name (e.g., Bench Press)',
                      hintStyle: TextStyle(color: subTextColor, fontSize: 13),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                CraftErrorShake(
                  controller: _shakeCtrl,
                  child: Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextField(
                          key: const Key('quick_pr_weight_field'),
                          controller: _weightCtrl,
                          autofocus: !_useCustom,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          maxLength: 7,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                          ],
                          onChanged: (_) => _shakeCtrl.clearError(),
                          style: TextStyle(color: textColor, fontSize: 18, fontWeight: FontWeight.bold),
                          cursorColor: accent,
                          decoration: InputDecoration(
                            counterText: '',
                            filled: true,
                            fillColor: fieldBg,
                            labelText: 'Weight',
                            labelStyle: TextStyle(color: subTextColor, fontSize: 13),
                            suffixText: unit,
                            suffixStyle: TextStyle(color: subTextColor),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          key: const Key('quick_pr_reps_field'),
                          controller: _repsCtrl,
                          keyboardType: TextInputType.number,
                          maxLength: 4,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          style: TextStyle(color: textColor, fontSize: 18, fontWeight: FontWeight.bold),
                          cursorColor: accent,
                          decoration: InputDecoration(
                            counterText: '',
                            filled: true,
                            fillColor: fieldBg,
                            labelText: 'Reps',
                            labelStyle: TextStyle(color: subTextColor, fontSize: 13),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final useKg in const [false, true]) ...[
                      BouncingWidget(
                        onTap: () {
                          if (widget.appState.isKg != useKg) {
                            widget.appState.toggleWeightUnit();
                          }
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                          decoration: BoxDecoration(
                            color: widget.appState.isKg == useKg ? accent : fieldBg,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            useKg ? 'kg' : 'lbs',
                            style: TextStyle(
                              color: widget.appState.isKg == useKg ? onAccent : textColor,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ],
            ),
          ),
          actions: [
            BouncingWidget(
              onTap: () => Navigator.pop(context),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Text('Cancel', style: TextStyle(color: subTextColor, fontWeight: FontWeight.w600)),
              ),
            ),
            BouncingWidget(
              key: const Key('quick_pr_save_btn'),
              onTap: () {
                final String name = _useCustom
                    ? _customExerciseCtrl.text.trim()
                    : (_selectedExercise ?? '');
                final double? weight = double.tryParse(_weightCtrl.text.trim());
                if (name.isEmpty || weight == null || !weight.isFinite || weight <= 0 || weight > 2000.0) {
                  _shakeCtrl.shake('Enter details');
                  return;
                }
                final int reps = (int.tryParse(_repsCtrl.text.trim()) ?? 1).clamp(1, 1000);
                final bool isPR = widget.appState.addWeightRecord(name, weight, unit, reps);
                FocusManager.instance.primaryFocus?.unfocus();
                Navigator.pop(context);
                CraftToast.show(
                  context,
                  message: isPR
                      ? 'New PR: $name ${weight == weight.roundToDouble() ? weight.toInt() : weight} $unit × $reps'
                      : 'Saved: $name ${weight == weight.roundToDouble() ? weight.toInt() : weight} $unit × $reps',
                );
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text('Save', style: TextStyle(color: onAccent, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        );
      },
    );
  }
}