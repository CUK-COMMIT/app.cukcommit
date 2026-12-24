import 'package:cuk_commit/core/constants/color_constants.dart';
import 'package:cuk_commit/core/routes/route_names.dart';
import 'package:cuk_commit/features/chat/providers/chat_provider.dart';
import 'package:cuk_commit/features/matching/screens/discover_screen.dart';
import 'package:cuk_commit/shared/layout/main_shell.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class MainLayout extends StatefulWidget {
  final Widget child;
  final int currentIndex;

  const MainLayout({
    Key? key,
    required this.child,
    required this.currentIndex,
  }) : super(key: key);

  @override
  State<MainLayout> createState() => _MainLayoutState();
}

class _MainLayoutState extends State<MainLayout> {
  bool _allowSwipe = true;

  void _onItemTapped(int index, BuildContext context) {
    final shell = MainShellScope.maybeOf(context);
    if (shell != null) {
      shell.switchTab(index);
      return;
    }

    if (index == widget.currentIndex) return;

    switch (index) {
      case 0:
        Navigator.pushReplacementNamed(context, RouteNames.discover);
        break;
      case 1:
        Navigator.pushReplacementNamed(context, RouteNames.messages);
        break;
      case 2:
        Navigator.pushReplacementNamed(context, RouteNames.confessions);
        break;
      case 3:
        Navigator.pushReplacementNamed(context, RouteNames.settings);
        break;
    }
  }

  void _handleSwipe(DragEndDetails details) {
    if (!_allowSwipe) return;
    final lock = DiscoverSwipeLock.of(context)?.value ?? false;
    if (lock) return;

    final velocity = details.primaryVelocity ?? 0;

    if (velocity > 250) {
      final newIndex = (widget.currentIndex - 1).clamp(0, 3);
      _onItemTapped(newIndex, context);
  } else if (velocity < -250) {
    final newIndex = (widget.currentIndex + 1).clamp(0, 3);
    _onItemTapped(newIndex, context);
  }
}


  @override
  Widget build(BuildContext context) {
    final shell = MainShellScope.maybeOf(context);
    if (shell != null) {
      return GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: (_) => _allowSwipe = true,
        onHorizontalDragUpdate: (details) {
          if (details.delta.dx.abs() < details.delta.dy.abs()) {
            _allowSwipe = false;
          }
        },
        onHorizontalDragEnd: _handleSwipe,
        child: widget.child,
      );
    }

    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,

        // lock swipe when inner widgets (like image swipers) are dragging
        onHorizontalDragStart: (_) => _allowSwipe = true,
        onHorizontalDragUpdate: (details) {
          if (details.delta.dx.abs() < details.delta.dy.abs()) {
            _allowSwipe = false; // vertical scroll → do not trigger page swipe
          }
        },
        onHorizontalDragEnd: _handleSwipe,

        child: widget.child,
      ),

      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: BottomNavigationBar(
          currentIndex: widget.currentIndex,
          onTap: (index) => _onItemTapped(index, context),
          type: BottomNavigationBarType.fixed,
          backgroundColor: isDarkMode ? AppColors.backgroundDark : Colors.white,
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
            const BottomNavigationBarItem(
              icon: Icon(Icons.explore),
              label: 'Discover',
            ),
            BottomNavigationBarItem(
              icon: Consumer<ChatProvider>(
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
              label: 'Messages',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.mood),
              label: 'Confess',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.settings),
              label: 'Settings',
            ),
          ],
        ),
      ),
    );
  }
}
