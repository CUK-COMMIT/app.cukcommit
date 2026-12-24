import 'package:cuk_commit/core/constants/color_constants.dart';
import 'package:cuk_commit/core/constants/text_styles.dart';
import 'package:cuk_commit/core/services/analytics_service.dart';
import 'package:cuk_commit/core/services/preferences_service.dart';
import 'package:cuk_commit/shared/layout/main_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

class _TutorialStep {
  final String title;
  final String description;
  final IconData icon;
  final Color accentColor;
  final List<_GestureTip> tips;

  const _TutorialStep({
    required this.title,
    required this.description,
    required this.icon,
    required this.accentColor,
    required this.tips,
  });
}

class _GestureTip {
  final IconData icon;
  final String label;
  final String detail;

  const _GestureTip({
    required this.icon,
    required this.label,
    required this.detail,
  });
}

/// Combined onboarding guide: teaches gestures & accessibility first, then
/// transitions straight into the live spotlight ("tap here") walkthrough on
/// the real app tabs.
class AppTutorialScreen extends StatefulWidget {
  final bool fromSettings;

  const AppTutorialScreen({super.key, this.fromSettings = false});

  @override
  State<AppTutorialScreen> createState() => _AppTutorialScreenState();
}

class _AppTutorialScreenState extends State<AppTutorialScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  static const List<_TutorialStep> _steps = [
    _TutorialStep(
      title: 'Welcome to CUK Commit',
      description:
          'Move around effortlessly using the bottom bar or a quick horizontal swipe.',
      icon: Icons.explore_rounded,
      accentColor: AppColors.primary,
      tips: [
        _GestureTip(
          icon: Icons.touch_app_rounded,
          label: 'Tap bottom tabs',
          detail:
              'Switch instantly between Discover, Messages, Confess, and Settings.',
        ),
        _GestureTip(
          icon: Icons.swipe_rounded,
          label: 'Swipe left or right',
          detail:
              'Slide across the screen body to jump to the previous or next tab.',
        ),
      ],
    ),
    _TutorialStep(
      title: 'Discover Matches',
      description:
          'Browse campus profiles smoothly with gestures built for one-handed use.',
      icon: Icons.style_rounded,
      accentColor: Color(0xFFE91E63),
      tips: [
        _GestureTip(
          icon: Icons.swipe_left_rounded,
          label: 'Swipe left or right',
          detail: 'Flip through match cards directly in your Discover feed.',
        ),
        _GestureTip(
          icon: Icons.open_in_new_rounded,
          label: 'Tap a card',
          detail:
              'Open full profile details, bio, interests, and icebreakers.',
        ),
        _GestureTip(
          icon: Icons.pan_tool_alt_rounded,
          label: 'Long-press a photo',
          detail: 'Open quick actions on a match photo.',
        ),
      ],
    ),
    _TutorialStep(
      title: 'Photos & Profile Details',
      description:
          'Inspect match galleries and share moments with simple gestures.',
      icon: Icons.photo_library_rounded,
      accentColor: Color(0xFF9C27B0),
      tips: [
        _GestureTip(
          icon: Icons.view_carousel_rounded,
          label: 'Swipe gallery photos',
          detail:
              'Slide left or right inside Match Details to view every photo.',
        ),
        _GestureTip(
          icon: Icons.share_rounded,
          label: 'Long-press to share',
          detail: 'Hold any profile photo to bring up sharing options.',
        ),
      ],
    ),
    _TutorialStep(
      title: 'Chats & Notifications',
      description:
          'Stay on top of conversations and alerts without hunting for tiny buttons.',
      icon: Icons.chat_bubble_rounded,
      accentColor: Color(0xFF2196F3),
      tips: [
        _GestureTip(
          icon: Icons.reply_rounded,
          label: 'Swipe a message',
          detail: 'Slide a chat bubble to quickly reply or interact.',
        ),
        _GestureTip(
          icon: Icons.more_horiz_rounded,
          label: 'Long-press a message',
          detail: 'Hold any message to reveal extra message options.',
        ),
        _GestureTip(
          icon: Icons.delete_outline_rounded,
          label: 'Delete a conversation',
          detail:
              'Swipe left or long-press any chat in Messages to delete it.',
        ),
        _GestureTip(
          icon: Icons.notifications_off_rounded,
          label: 'Swipe notifications',
          detail: 'Swipe left or right on a notification to dismiss it.',
        ),
      ],
    ),
    _TutorialStep(
      title: 'Confess & Accessibility',
      description:
          'Every gesture also has button alternatives and full screen-reader support.',
      icon: Icons.accessibility_new_rounded,
      accentColor: Color(0xFF009688),
      tips: [
        _GestureTip(
          icon: Icons.record_voice_over_rounded,
          label: 'Screen-reader ready',
          detail:
              'Buttons, tabs, and steps include semantic labels for TalkBack and VoiceOver.',
        ),
        _GestureTip(
          icon: Icons.contrast_rounded,
          label: 'Dark & Light mode',
          detail:
              'Toggle theme contrast anytime from Settings, and replay this guide whenever you like.',
        ),
        _GestureTip(
          icon: Icons.motion_photos_off_rounded,
          label: 'Reduce Motion respected',
          detail:
              'Animations simplify automatically when Reduce Motion is enabled in device settings.',
        ),
      ],
    ),
  ];

  bool get _isLastPage => _currentPage == _steps.length - 1;

  @override
  void initState() {
    super.initState();
    AnalyticsService.instance.capture('tutorial_started', properties: {
      'type': 'slides',
      'from_settings': widget.fromSettings,
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _announceStep(int index) {
    final step = _steps[index];
    SemanticsService.sendAnnouncement(
      View.of(context),
      'Step ${index + 1} of ${_steps.length}: ${step.title}',
      TextDirection.ltr,
    );
  }

  Future<void> _goToPage(int index) async {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _pageController.jumpToPage(index);
    } else {
      await _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _finish({bool skipped = false, bool startSpotlight = false}) async {
    await PreferencesService.setTutorialSeen();
    await AnalyticsService.instance.capture(
      skipped ? 'tutorial_skipped' : 'tutorial_slides_completed',
      properties: {'step': _currentPage + 1, 'start_spotlight': startSpotlight},
    );

    if (!mounted) return;

    if (widget.fromSettings) {
      Navigator.pop(context, startSpotlight);
      return;
    }

    // Enter MainShell and optionally launch the live spotlight tour over real tabs
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 200),
        pageBuilder: (_, __, ___) =>
            MainShell(initialIndex: 0, forceTour: startSpotlight),
        transitionsBuilder: (_, animation, __, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDarkMode ? Colors.white : AppColors.textPrimaryLight;
    final subtitleColor =
        isDarkMode ? Colors.grey.shade300 : Colors.grey.shade700;
    final cardColor = isDarkMode ? AppColors.cardDark : Colors.white;
    final bgColor =
        isDarkMode ? AppColors.backgroundDark : Colors.grey.shade50;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Column(
          children: [
            // Top bar with step counter & Skip button
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Semantics(
                    liveRegion: true,
                    label: 'Step ${_currentPage + 1} of ${_steps.length}',
                    child: Text(
                      '${_currentPage + 1} / ${_steps.length}',
                      style: TextStyle(
                        color: subtitleColor,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _finish(skipped: true, startSpotlight: false),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(64, 48),
                      foregroundColor: AppColors.primary,
                    ),
                    child: const Text(
                      'Skip',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Swipeable tutorial pages
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: _steps.length,
                onPageChanged: (index) {
                  setState(() => _currentPage = index);
                  _announceStep(index);
                },
                itemBuilder: (context, index) {
                  final step = _steps[index];
                  return SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 8,
                    ),
                    child: Column(
                      children: [
                        ExcludeSemantics(
                          child: Container(
                            width: 96,
                            height: 96,
                            decoration: BoxDecoration(
                              color: step.accentColor.withValues(alpha: 0.14),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              step.icon,
                              size: 48,
                              color: step.accentColor,
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        Semantics(
                          header: true,
                          child: Text(
                            step.title,
                            style: AppTextStyles.h1Light.copyWith(
                              color: textColor,
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          step.description,
                          style: AppTextStyles.bodyMediumLight.copyWith(
                            color: subtitleColor,
                            fontSize: 16,
                            height: 1.45,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 28),
                        ...step.tips.map(
                          (tip) => Semantics(
                            container: true,
                            label: '${tip.label}. ${tip.detail}',
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 14),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: cardColor,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: isDarkMode
                                      ? Colors.grey.shade800
                                      : Colors.grey.shade200,
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ExcludeSemantics(
                                    child: Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: step.accentColor
                                            .withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Icon(
                                        tip.icon,
                                        color: step.accentColor,
                                        size: 24,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: ExcludeSemantics(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            tip.label,
                                            style: TextStyle(
                                              color: textColor,
                                              fontSize: 16,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            tip.detail,
                                            style: TextStyle(
                                              color: subtitleColor,
                                              fontSize: 14,
                                              height: 1.4,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),

            // Progress dots & accessible Back/Next controls
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
              child: Column(
                children: [
                  Semantics(
                    label:
                        'Tutorial progress: page ${_currentPage + 1} of ${_steps.length}',
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(_steps.length, (index) {
                        final active = index == _currentPage;
                        return AnimatedContainer(
                          duration: reduceMotion
                              ? Duration.zero
                              : const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: active ? 24 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: active
                                ? AppColors.primary
                                : (isDarkMode
                                    ? Colors.grey.shade700
                                    : Colors.grey.shade300),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        );
                      }),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      if (_currentPage > 0) ...[
                        OutlinedButton(
                          onPressed: () => _goToPage(_currentPage - 1),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(96, 52),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            side: BorderSide(
                              color: isDarkMode
                                  ? Colors.grey.shade700
                                  : Colors.grey.shade400,
                            ),
                          ),
                          child: Text(
                            'Back',
                            style: TextStyle(
                              color: textColor,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: ElevatedButton(
                          onPressed: _isLastPage
                              ? () => _finish(
                                    skipped: false,
                                    startSpotlight: true,
                                  )
                              : () => _goToPage(_currentPage + 1),
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(double.infinity, 52),
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            elevation: 0,
                          ),
                          child: Text(
                            _isLastPage ? 'Start Live Tour' : 'Next',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
