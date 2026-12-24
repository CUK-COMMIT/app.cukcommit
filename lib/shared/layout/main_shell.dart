import 'package:cuk_commit/core/constants/color_constants.dart';
import 'package:cuk_commit/core/services/analytics_service.dart';
import 'package:cuk_commit/core/services/preferences_service.dart';
import 'package:cuk_commit/features/chat/providers/chat_provider.dart';
import 'package:cuk_commit/features/chat/screens/chat_list_screen.dart';
import 'package:cuk_commit/features/confessions/screens/confessions_screen.dart';
import 'package:cuk_commit/features/matching/screens/discover_screen.dart';
import 'package:cuk_commit/features/profile/screens/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:showcaseview/showcaseview.dart';

/// Allows descendant widgets (like [MainLayout] and [SettingsScreen]) to switch
/// tabs in place or replay the live spotlight tutorial.
class MainShellScope extends InheritedWidget {
  final int currentIndex;
  final ValueChanged<int> switchTab;
  final VoidCallback startTour;

  const MainShellScope({
    super.key,
    required this.currentIndex,
    required this.switchTab,
    required this.startTour,
    required super.child,
  });

  static MainShellScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<MainShellScope>();
  }

  @override
  bool updateShouldNotify(MainShellScope oldWidget) =>
      oldWidget.currentIndex != currentIndex;
}

/// Persistent 4-tab shell backed by a lazily populated [IndexedStack] and a
/// live [ShowCaseWidget] spotlight walkthrough on first entry.
class MainShell extends StatefulWidget {
  final int initialIndex;
  final bool forceTour;

  const MainShell({
    super.key,
    this.initialIndex = 0,
    this.forceTour = false,
  });

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  final GlobalKey _discoverTabKey = GlobalKey();
  final GlobalKey _messagesTabKey = GlobalKey();
  final GlobalKey _confessTabKey = GlobalKey();
  final GlobalKey _settingsTabKey = GlobalKey();

  late int _currentIndex;
  late final List<Widget?> _tabs;
  bool _tourChecked = false;
  BuildContext? _showcaseContext;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, 3);
    _tabs = List<Widget?>.filled(4, null);
    _ensureTabBuilt(_currentIndex);
  }

  void _ensureTabBuilt(int index) {
    if (_tabs[index] != null) return;
    switch (index) {
      case 0:
        _tabs[0] = const DiscoverScreen();
        break;
      case 1:
        _tabs[1] = const ChatListScreen();
        break;
      case 2:
        _tabs[2] = const ConfessionsScreen();
        break;
      case 3:
        _tabs[3] = const SettingsScreen();
        break;
    }
  }

  void _switchTab(int index) {
    final target = index.clamp(0, 3);
    if (target == _currentIndex) return;
    setState(() {
      _ensureTabBuilt(target);
      _currentIndex = target;
    });
  }

  void _startTour() {
    final sc = _showcaseContext;
    if (sc == null || !mounted) return;

    AnalyticsService.instance.capture('tutorial_started', properties: {
      'type': 'spotlight',
    });

    ShowCaseWidget.of(sc).startShowCase([
      _discoverTabKey,
      _messagesTabKey,
      _confessTabKey,
      _settingsTabKey,
    ]);
  }

  Future<void> _maybeAutoStartTour() async {
    if (_tourChecked) return;
    _tourChecked = true;

    if (widget.forceTour) {
      await Future.delayed(const Duration(milliseconds: 350));
      if (!mounted) return;
      _startTour();
    }
  }

  Future<void> _onTourFinished() async {
    await PreferencesService.setTutorialSeen();
    await AnalyticsService.instance.capture('tutorial_completed', properties: {
      'type': 'spotlight',
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final tooltipBg = isDarkMode ? Colors.grey.shade900 : Colors.white;
    final tooltipText = isDarkMode ? Colors.white : AppColors.textPrimaryLight;

    return ShowCaseWidget(
      onFinish: _onTourFinished,
      enableAutoScroll: false,
      blurValue: 0,
      builder: (showcaseCtx) {
        _showcaseContext = showcaseCtx;
        if (!_tourChecked) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _maybeAutoStartTour();
          });
        }

        return MainShellScope(
          currentIndex: _currentIndex,
          switchTab: _switchTab,
          startTour: _startTour,
          child: Scaffold(
            body: IndexedStack(
              index: _currentIndex,
              children: List<Widget>.generate(
                4,
                (i) => _tabs[i] ?? const SizedBox.shrink(),
              ),
            ),
            bottomNavigationBar: Container(
              decoration: BoxDecoration(
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 10,
                    offset: const Offset(0, -5),
                  ),
                ],
              ),
              child: BottomNavigationBar(
                currentIndex: _currentIndex,
                onTap: _switchTab,
                type: BottomNavigationBarType.fixed,
                backgroundColor:
                    isDarkMode ? AppColors.backgroundDark : Colors.white,
                selectedItemColor: AppColors.primary,
                unselectedItemColor:
                    isDarkMode ? Colors.grey.shade500 : Colors.grey.shade600,
                showSelectedLabels: true,
                showUnselectedLabels: true,
                selectedLabelStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
                unselectedLabelStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.normal,
                ),
                elevation: 0,
                items: [
                  BottomNavigationBarItem(
                    icon: Showcase(
                      key: _discoverTabKey,
                      title: '1/4 · Discover Matches',
                      description:
                          'Tap here to browse matches. Swipe cards left or right, tap to open profile, or long-press a photo for quick actions.',
                      tooltipBackgroundColor: tooltipBg,
                      textColor: tooltipText,
                      titleTextStyle: TextStyle(
                        color: tooltipText,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                      descTextStyle: TextStyle(
                        color: tooltipText.withValues(alpha: 0.85),
                        fontSize: 13,
                        height: 1.35,
                      ),
                      targetBorderRadius: BorderRadius.circular(12),
                      disableMovingAnimation: reduceMotion,
                      disableScaleAnimation: reduceMotion,
                      child: const Icon(Icons.explore),
                    ),
                    label: 'Discover',
                  ),
                  BottomNavigationBarItem(
                    icon: Showcase(
                      key: _messagesTabKey,
                      title: '2/4 · Messages',
                      description:
                          'Tap here to chat with matches. Swipe a message to reply, long-press for options, or swipe/long-press a chat to delete it.',
                      tooltipBackgroundColor: tooltipBg,
                      textColor: tooltipText,
                      titleTextStyle: TextStyle(
                        color: tooltipText,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                      descTextStyle: TextStyle(
                        color: tooltipText.withValues(alpha: 0.85),
                        fontSize: 13,
                        height: 1.35,
                      ),
                      targetBorderRadius: BorderRadius.circular(12),
                      disableMovingAnimation: reduceMotion,
                      disableScaleAnimation: reduceMotion,
                      child: Consumer<ChatProvider>(
                        builder: (context, chatProvider, child) {
                          final hasUnread = chatProvider.totalUnreadCount > 0;
                          return Stack(
                            clipBehavior: Clip.none,
                            children: [
                              const Icon(Icons.chat_bubble),
                              if (hasUnread)
                                Positioned(
                                  right: -3,
                                  top: -3,
                                  child: Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: BoxDecoration(
                                      color: Colors.red,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: isDarkMode
                                            ? AppColors.backgroundDark
                                            : Colors.white,
                                        width: 1.5,
                                      ),
                                    ),
                                    constraints: const BoxConstraints(
                                      minWidth: 10,
                                      minHeight: 10,
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                    label: 'Messages',
                  ),
                  BottomNavigationBarItem(
                    icon: Showcase(
                      key: _confessTabKey,
                      title: '3/4 · Confess',
                      description:
                          'Tap here to share and read anonymous campus confessions.',
                      tooltipBackgroundColor: tooltipBg,
                      textColor: tooltipText,
                      titleTextStyle: TextStyle(
                        color: tooltipText,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                      descTextStyle: TextStyle(
                        color: tooltipText.withValues(alpha: 0.85),
                        fontSize: 13,
                        height: 1.35,
                      ),
                      targetBorderRadius: BorderRadius.circular(12),
                      disableMovingAnimation: reduceMotion,
                      disableScaleAnimation: reduceMotion,
                      child: const Icon(Icons.mood),
                    ),
                    label: 'Confess',
                  ),
                  BottomNavigationBarItem(
                    icon: Showcase(
                      key: _settingsTabKey,
                      title: '4/4 · Settings',
                      description:
                          'Tap here to change or remove your profile photo, toggle dark mode, and replay this walkthrough anytime.',
                      tooltipBackgroundColor: tooltipBg,
                      textColor: tooltipText,
                      titleTextStyle: TextStyle(
                        color: tooltipText,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                      descTextStyle: TextStyle(
                        color: tooltipText.withValues(alpha: 0.85),
                        fontSize: 13,
                        height: 1.35,
                      ),
                      targetBorderRadius: BorderRadius.circular(12),
                      disableMovingAnimation: reduceMotion,
                      disableScaleAnimation: reduceMotion,
                      child: const Icon(Icons.settings),
                    ),
                    label: 'Settings',
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
