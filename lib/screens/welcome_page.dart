import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import '../state/workout_state.dart';
import '../widgets/animated_entrance.dart';
import '../widgets/bouncing_widget.dart';
import '../widgets/frosted_surface.dart';
import 'main_shell_page.dart';

class WelcomePage extends StatefulWidget {
  final WorkoutState appState;

  const WelcomePage({super.key, required this.appState});

  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> {
  static const Color _limeAccent = Color(0xFFE8F54F);

  final PageController _pageController = PageController();
  final TextEditingController _nameController = TextEditingController();
  int _currentPage = 0;

  bool _isPickingImage = false;
  bool _isFinishing = false;
  Timer? _finishTimer;

  @override
  void initState() {
    super.initState();
    _nameController.text =
        widget.appState.userName != "My Name" ? widget.appState.userName : "";
  }

  @override
  void dispose() {
    _finishTimer?.cancel();
    _pageController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  void _nextPage() {
    HapticFeedback.lightImpact();
    _pageController.nextPage(
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
    );
  }

  void _prevPage() {
    HapticFeedback.lightImpact();
    _pageController.previousPage(
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
    );
  }

  void _finishOnboarding() {
    if (_isFinishing) return;
    HapticFeedback.heavyImpact();

    if (_nameController.text.trim().isNotEmpty) {
      widget.appState.updateUserName(_nameController.text.trim());
    }

    setState(() {
      _isFinishing = true;
    });

    _finishTimer?.cancel();
    _finishTimer = Timer(const Duration(milliseconds: 260), () {
      if (!mounted) return;
      widget.appState.completeFirstLaunch();
      Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 460),
          pageBuilder: (context, animation, secondaryAnimation) =>
              MainShellPage(appState: widget.appState),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final Animation<double> curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
            );
            return FadeTransition(
              opacity: curved,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.985, end: 1.0).animate(curved),
                child: child,
              ),
            );
          },
        ),
      );
    });
  }

  Future<void> _pickProfileImage() async {
    if (_isPickingImage) return;
    setState(() => _isPickingImage = true);

    try {
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(source: ImageSource.gallery);

      if (image != null) {
        final croppedFile = await ImageCropper().cropImage(
          sourcePath: image.path,
          aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
          uiSettings: [
            AndroidUiSettings(
              toolbarTitle: 'Profile Picture',
              toolbarColor: const Color(0xFF121212),
              toolbarWidgetColor: Colors.white,
              initAspectRatio: CropAspectRatioPreset.square,
              lockAspectRatio: true,
              cropStyle: CropStyle.circle,
            ),
          ],
        );

        if (croppedFile != null) {
          widget.appState.updateProfileImage(croppedFile.path);
          if (mounted) setState(() {});
        }
      }
    } catch (e) {
      debugPrint("Error picking image: $e");
    } finally {
      if (mounted) setState(() => _isPickingImage = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.of(context).padding.bottom;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          AnimatedOpacity(
            opacity: _isFinishing ? 0.0 : 1.0,
            duration: const Duration(milliseconds: 280),
            child: Stack(
              children: [
                PageView(
                  controller: _pageController,
                  physics: const NeverScrollableScrollPhysics(),
                  onPageChanged: (index) => setState(() => _currentPage = index),
                  children: [
                    _buildFeatureSlide(
                      pageIndex: 0,
                      imagePath: 'assets/welcome_bg.webp',
                      eyebrow: 'MY WORKOUTS  •  v2.5.0',
                      titleParts: ('Every\n', 'Rep ', 'Counts'),
                      subtitle:
                          'Build daily splits with RPE tracking, personal records, and a live rest notification.',
                      chips: const [
                        (Icons.fitness_center_rounded, 'Daily Splits'),
                        (Icons.notifications_active_outlined, 'Live Rest Pill'),
                        (Icons.format_quote_rounded, 'Custom Quotes'),
                      ],
                    ),
                    _buildFeatureSlide(
                      pageIndex: 1,
                      imagePath: 'assets/onboard2.webp',
                      eyebrow: 'OUTDOOR GPS & TIMER',
                      titleParts: ('Run With\n', 'Zero ', 'Limits'),
                      subtitle:
                          'Map outdoor runs across four map styles, switch to Indoor Timer, and track calorie burn.',
                      chips: const [
                        (Icons.map_outlined, '4 Map Styles'),
                        (Icons.local_fire_department_rounded, 'Calorie Profile'),
                        (Icons.flag_outlined, 'Goal Pacing'),
                      ],
                    ),
                    _buildFeatureSlide(
                      pageIndex: 2,
                      imagePath: 'assets/onboard3.webp',
                      eyebrow: 'BODY ATLAS & PR CHARTS',
                      titleParts: ('Master\nYour ', 'Physique', ''),
                      subtitle:
                          'Tap Male & Female anatomical muscle zones, track body metrics, and chart strength growth.',
                      chips: const [
                        (Icons.accessibility_new_rounded, 'Male & Female Atlas'),
                        (Icons.show_chart_rounded, '1RM Curves'),
                        (Icons.straighten_rounded, 'Progress Logs'),
                      ],
                    ),
                    _buildFeatureSlide(
                      pageIndex: 3,
                      imagePath: 'assets/onboard4.webp',
                      eyebrow: 'CONNECTED & CRAFTED',
                      titleParts: ('Private.\nFluid. ', 'Yours.', ''),
                      subtitle:
                          'Sync wearables with Health Connect, theme with Material You & Frosted Glass, and back up to Drive.',
                      chips: const [
                        (Icons.favorite_border_rounded, 'Health Connect'),
                        (Icons.blur_on_rounded, 'Frosted & Icons'),
                        (Icons.cloud_done_outlined, 'Drive & JSON'),
                      ],
                    ),
                    _buildProfileSlide(bottomInset: bottomInset),
                  ],
                ),

                // Bottom Navigation Bar + Animated Dots
                Align(
                  alignment: Alignment.bottomCenter,
                  child: SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.only(
                        left: 24.0,
                        right: 24.0,
                        bottom: 24.0,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(5, (dotIdx) {
                              final bool active = _currentPage == dotIdx;
                              return AnimatedContainer(
                                duration: const Duration(milliseconds: 280),
                                curve: Curves.easeOutCubic,
                                margin: const EdgeInsets.symmetric(horizontal: 4),
                                width: active ? 24 : 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: active
                                      ? _limeAccent
                                      : Colors.white.withValues(alpha: 0.28),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                              );
                            }),
                          ),
                          const SizedBox(height: 16),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 340),
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeInCubic,
                            transitionBuilder: (child, animation) => FadeTransition(
                              opacity: animation,
                              child: ScaleTransition(
                                scale: Tween<double>(begin: 0.96, end: 1.0)
                                    .animate(animation),
                                child: child,
                              ),
                            ),
                            child: _currentPage == 0
                                ? IosSlideToStart(
                                    key: const ValueKey('slider'),
                                    onComplete: _nextPage,
                                  )
                                : _buildNavPill(
                                    key: const ValueKey('pill'),
                                    text: _currentPage == 4 ? "Let's Go!" : 'Continue',
                                    isLast: _currentPage == 4,
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Top-Right Skip Pill on Profile Step
                SafeArea(
                  child: Align(
                    alignment: Alignment.topRight,
                    child: IgnorePointer(
                      ignoring: _currentPage != 4,
                      child: AnimatedOpacity(
                        opacity: _currentPage == 4 ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 280),
                        child: AnimatedScale(
                          scale: _currentPage == 4 ? 1.0 : 0.9,
                          duration: const Duration(milliseconds: 280),
                          curve: Curves.easeOutBack,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 14.0, right: 20.0),
                            child: BouncingWidget(
                              key: const Key('welcome_skip_button'),
                              onTap: _currentPage == 4 ? _finishOnboarding : null,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.16),
                                    width: 0.7,
                                  ),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Skip',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    SizedBox(width: 2),
                                    Icon(
                                      Icons.chevron_right_rounded,
                                      color: Colors.white70,
                                      size: 18,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureSlide({
    required int pageIndex,
    required String imagePath,
    required String eyebrow,
    required (String, String, String) titleParts,
    required String subtitle,
    required List<(IconData, String)> chips,
  }) {
    final bool isActive = _currentPage == pageIndex;
    return Stack(
      key: Key('welcome_slide_$pageIndex'),
      children: [
        Positioned.fill(
          child: TweenAnimationBuilder<double>(
            key: ValueKey('bg_zoom_${pageIndex}_$isActive'),
            tween: Tween<double>(begin: 1.05, end: 1.0),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (context, scale, child) {
              return Transform.scale(scale: scale, child: child);
            },
            child: Image.asset(imagePath, fit: BoxFit.cover, cacheHeight: 1400),
          ),
        ),
        _buildDarkGradient(),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.only(left: 24.0, right: 24.0, bottom: 132.0),
            child: Align(
              alignment: Alignment.bottomLeft,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnimatedEntrance(
                    key: ValueKey('eyebrow_${pageIndex}_$isActive'),
                    index: 0,
                    slideOffset: 12,
                    delay: const Duration(milliseconds: 45),
                    duration: const Duration(milliseconds: 380),
                    child: _buildEyebrowPill(
                      key: Key('welcome_eyebrow_$pageIndex'),
                      label: eyebrow,
                    ),
                  ),
                  const SizedBox(height: 16),
                  AnimatedEntrance(
                    key: ValueKey('title_${pageIndex}_$isActive'),
                    index: 1,
                    slideOffset: 16,
                    delay: const Duration(milliseconds: 55),
                    duration: const Duration(milliseconds: 420),
                    child: _buildStylishTitle(
                      titleParts.$1,
                      titleParts.$2,
                      titleParts.$3,
                    ),
                  ),
                  const SizedBox(height: 16),
                  AnimatedEntrance(
                    key: ValueKey('sub_${pageIndex}_$isActive'),
                    index: 2,
                    slideOffset: 14,
                    delay: const Duration(milliseconds: 65),
                    duration: const Duration(milliseconds: 420),
                    child: _buildSubtitle(subtitle),
                  ),
                  const SizedBox(height: 18),
                  AnimatedEntrance(
                    key: ValueKey('chips_${pageIndex}_$isActive'),
                    index: 3,
                    slideOffset: 12,
                    delay: const Duration(milliseconds: 65),
                    duration: const Duration(milliseconds: 420),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final chip in chips) _buildFeatureChip(chip.$1, chip.$2),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildProfileSlide({required double bottomInset}) {
    final bool isActive = _currentPage == 4;
    final String? imgPath = widget.appState.profileImagePath;
    final bool hasProfileImg = imgPath != null && File(imgPath).existsSync();

    return Stack(
      key: const Key('welcome_slide_4'),
      children: [
        Positioned.fill(
          child: TweenAnimationBuilder<double>(
            key: ValueKey('bg_zoom_4_$isActive'),
            tween: Tween<double>(begin: 1.05, end: 1.0),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (context, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: Image.asset(
              'assets/onboard5.webp',
              fit: BoxFit.cover,
              cacheHeight: 1400,
            ),
          ),
        ),
        _buildDarkGradient(),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.only(left: 24.0, right: 24.0, bottom: 132.0),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: SingleChildScrollView(
                reverse: true,
                physics: const BouncingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    AnimatedEntrance(
                      key: ValueKey('eyebrow_4_$isActive'),
                      index: 0,
                      slideOffset: 12,
                      delay: const Duration(milliseconds: 45),
                      child: _buildEyebrowPill(
                        key: const Key('welcome_eyebrow_4'),
                        label: 'PROFILE SETUP',
                      ),
                    ),
                    const SizedBox(height: 16),
                    AnimatedEntrance(
                      key: ValueKey('title_4_$isActive'),
                      index: 1,
                      slideOffset: 16,
                      delay: const Duration(milliseconds: 55),
                      child: const Text(
                        "Who's lifting today?",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'WorkoutFont',
                          fontSize: 36,
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),
                    AnimatedEntrance(
                      key: ValueKey('avatar_4_$isActive'),
                      index: 2,
                      slideOffset: 14,
                      delay: const Duration(milliseconds: 65),
                      child: BouncingWidget(
                        onTap: _pickProfileImage,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _limeAccent.withValues(alpha: 0.45),
                              width: 1.5,
                            ),
                          ),
                          child: Stack(
                            alignment: Alignment.bottomRight,
                            children: [
                              CircleAvatar(
                                radius: 56,
                                backgroundColor: Colors.white.withValues(alpha: 0.12),
                                backgroundImage: hasProfileImg
                                    ? ResizeImage(FileImage(File(imgPath)), width: 250)
                                    : null,
                                child: !hasProfileImg
                                    ? const Icon(
                                        Icons.person_rounded,
                                        color: Colors.white54,
                                        size: 56,
                                      )
                                    : null,
                              ),
                              Container(
                                padding: const EdgeInsets.all(9),
                                decoration: BoxDecoration(
                                  color: _limeAccent,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.black, width: 3.5),
                                ),
                                child: const Icon(
                                  Icons.camera_alt_rounded,
                                  color: Colors.black,
                                  size: 17,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 26),
                    AnimatedEntrance(
                      key: ValueKey('name_4_$isActive'),
                      index: 3,
                      slideOffset: 12,
                      delay: const Duration(milliseconds: 65),
                      child: TextField(
                        key: const Key('welcome_name_input'),
                        controller: _nameController,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                        cursorColor: _limeAccent,
                        decoration: InputDecoration(
                          hintText: 'Enter your name',
                          hintStyle: TextStyle(
                            color: Colors.white.withValues(alpha: 0.35),
                          ),
                          enabledBorder: UnderlineInputBorder(
                            borderSide: BorderSide(
                              color: Colors.white.withValues(alpha: 0.30),
                            ),
                          ),
                          focusedBorder: const UnderlineInputBorder(
                            borderSide: BorderSide(color: _limeAccent, width: 1.6),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    AnimatedEntrance(
                      key: ValueKey('hint_4_$isActive'),
                      index: 4,
                      slideOffset: 10,
                      delay: const Duration(milliseconds: 65),
                      child: Text(
                        'Or sign in later with Google Drive to sync name & avatar automatically',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.56),
                          fontSize: 12,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEyebrowPill({Key? key, required String label}) {
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.18),
          width: 0.7,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              color: _limeAccent,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 7),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureChip(IconData icon, String label) {
    return AppFrostedSurface(
      enabled: widget.appState.frostedBlurEnabled,
      intensity: widget.appState.blurIntensity,
      baseColor: const Color(0xFF1A1A1D).withValues(alpha: 0.78),
      frostedColor: Colors.white.withValues(alpha: 0.12),
      isDark: true,
      borderRadius: BorderRadius.circular(99),
      border: Border.all(
        color: Colors.white.withValues(alpha: 0.16),
        width: 0.7,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: _limeAccent),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDarkGradient() {
    return const Positioned.fill(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.transparent,
              Color(0x45000000),
              Color(0xDD000000),
              Colors.black,
            ],
            stops: [0.0, 0.36, 0.70, 1.0],
          ),
        ),
      ),
    );
  }

  Widget _buildStylishTitle(String p1, String p2, String p3) {
    return RichText(
      text: TextSpan(
        style: const TextStyle(
          fontFamily: 'WorkoutFont',
          fontSize: 48,
          color: Colors.white,
          fontWeight: FontWeight.bold,
          height: 1.08,
        ),
        children: [
          TextSpan(text: p1),
          TextSpan(
            text: p2,
            style: const TextStyle(
              color: _limeAccent,
              fontStyle: FontStyle.italic,
            ),
          ),
          if (p3.isNotEmpty) TextSpan(text: p3),
        ],
      ),
    );
  }

  Widget _buildSubtitle(String text) {
    return Text(
      text,
      style: TextStyle(
        color: Colors.white.withValues(alpha: 0.84),
        fontSize: 15.5,
        height: 1.45,
      ),
    );
  }

  Widget _buildNavPill({required Key key, required String text, required bool isLast}) {
    final bool useBlur = widget.appState.frostedBlurEnabled;
    final double intensity = widget.appState.blurIntensity;

    return Row(
      key: key,
      children: [
        BouncingWidget(
          key: const Key('welcome_back_button'),
          onTap: _prevPage,
          child: AppFrostedSurface(
            enabled: useBlur,
            intensity: intensity,
            baseColor: const Color(0xFF1C1C1E).withValues(alpha: 0.9),
            frostedColor: Colors.white.withValues(alpha: 0.14),
            isDark: true,
            width: 62,
            height: 62,
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.15),
              width: 0.8,
            ),
            child: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: BouncingWidget(
            key: const Key('welcome_continue_button'),
            onTap: isLast ? _finishOnboarding : _nextPage,
            child: AppFrostedSurface(
              enabled: useBlur && !isLast,
              intensity: intensity,
              baseColor: isLast
                  ? _limeAccent
                  : const Color(0xFF1C1C1E).withValues(alpha: 0.9),
              frostedColor: Colors.white.withValues(alpha: 0.14),
              isDark: true,
              height: 62,
              borderRadius: BorderRadius.circular(35),
              border: isLast
                  ? null
                  : Border.all(
                      color: Colors.white.withValues(alpha: 0.15),
                      width: 0.8,
                    ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 240),
                switchInCurve: Curves.easeOutCubic,
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: ScaleTransition(
                    scale: Tween<double>(begin: 0.94, end: 1.0).animate(anim),
                    child: child,
                  ),
                ),
                child: Row(
                  key: ValueKey('pill_content_$isLast'),
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      text,
                      style: TextStyle(
                        color: isLast ? Colors.black : Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      isLast ? Icons.check_rounded : Icons.arrow_forward_rounded,
                      size: 19,
                      color: isLast ? Colors.black : _limeAccent,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------
// CUSTOM IOS-STYLE SLIDER ENGINE (Used on Page 1)
// ---------------------------------------------------------
class IosSlideToStart extends StatefulWidget {
  final VoidCallback onComplete;

  const IosSlideToStart({super.key, required this.onComplete});

  @override
  State<IosSlideToStart> createState() => _IosSlideToStartState();
}

class _IosSlideToStartState extends State<IosSlideToStart>
    with TickerProviderStateMixin {
  double _dragPosition = 0.0;
  bool _isCompleted = false;

  late final AnimationController _snapController;
  late final CurvedAnimation _snapCurve;
  late Animation<double> _snapAnimation;
  late final AnimationController _shimmerController;

  @override
  void initState() {
    super.initState();
    _snapController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _snapCurve = CurvedAnimation(parent: _snapController, curve: Curves.easeOutBack);
    _snapAnimation = ConstantTween<double>(0.0).animate(_snapCurve);
    _snapController.addListener(() {
      if (mounted) {
        setState(() {
          _dragPosition = _snapAnimation.value;
        });
      }
    });

    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _snapCurve.dispose();
    _snapController.dispose();
    _shimmerController.dispose();
    super.dispose();
  }

  void _onDragUpdate(DragUpdateDetails details, double maxWidth) {
    if (_isCompleted) return;
    setState(() {
      _dragPosition += details.delta.dx;
      if (_dragPosition < 0) _dragPosition = 0;
      final maxDrag = maxWidth - 70;
      if (_dragPosition > maxDrag) _dragPosition = maxDrag;
    });
  }

  void _onDragEnd(DragEndDetails details, double maxWidth) {
    if (_isCompleted) return;
    final maxDrag = maxWidth - 70;

    if (_dragPosition > maxDrag * 0.8) {
      setState(() {
        _dragPosition = maxDrag;
        _isCompleted = true;
      });
      widget.onComplete();
    } else {
      _snapAnimation = Tween<double>(begin: _dragPosition, end: 0.0)
          .animate(_snapCurve);
      _snapController.forward(from: 0.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double maxWidth = constraints.maxWidth;
        final double maxDrag = (maxWidth - 70).clamp(1.0, double.infinity);
        final double progress = (_dragPosition / maxDrag).clamp(0.0, 1.0);
        final double textOpacity =
            (1.0 - (_dragPosition / (maxDrag * 0.5))).clamp(0.0, 1.0);

        return Container(
          key: const Key('welcome_slide_to_start'),
          height: 70,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(35),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.14),
              width: 1,
            ),
          ),
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              if (progress > 0.01)
                Positioned.fill(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: (0.14 + progress * 0.86).clamp(0.0, 1.0),
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFFE8F54F)
                              .withValues(alpha: 0.16 * progress),
                          borderRadius: BorderRadius.circular(35),
                        ),
                      ),
                    ),
                  ),
                ),
              Center(
                child: AnimatedBuilder(
                  animation: _shimmerController,
                  builder: (context, child) {
                    final double shimmerOpacity =
                        0.32 + (_shimmerController.value * 0.68);
                    return Opacity(
                      opacity: textOpacity * shimmerOpacity,
                      child: child,
                    );
                  },
                  child: const Text(
                    'slide to get started',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 17.5,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: _dragPosition + 7,
                child: GestureDetector(
                  onHorizontalDragUpdate: (details) =>
                      _onDragUpdate(details, maxWidth),
                  onHorizontalDragEnd: (details) =>
                      _onDragEnd(details, maxWidth),
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F54F),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFE8F54F).withValues(alpha: 0.35),
                          blurRadius: 12,
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.arrow_forward_ios_rounded,
                      color: Colors.black,
                      size: 22,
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
