import 'dart:async';

import 'package:flutter/material.dart';
import 'package:cuk_commit/core/constants/string_constants.dart';
import 'package:cuk_commit/core/providers/theme_provider.dart';
import 'package:cuk_commit/core/routes/app_router.dart';
import 'package:cuk_commit/core/services/analytics_service.dart';
import 'package:cuk_commit/core/theme/app_theme.dart';
import 'package:cuk_commit/features/profile/providers/profile_provider.dart';
import 'package:posthog_flutter/posthog_flutter.dart';
import 'package:provider/provider.dart';

class App extends StatefulWidget {
  final GlobalKey<NavigatorState> navigatorKey;

  const App({super.key, required this.navigatorKey});

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> with WidgetsBindingObserver {

  Timer? _presenceTimer;

  void _startPresenceHeartbeat() {
    _presenceTimer?.cancel();
    _presenceTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      context.read<ProfileProvider>().updateLastSeen();
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startPresenceHeartbeat();
    // Update online status on app start
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ProfileProvider>().updateLastSeen();
    });
  }

  @override
  void dispose() {
    _presenceTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<ProfileProvider>().updateLastSeen();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ThemeProvider>(
      builder: (context, themeProvider, _) {
        return GestureDetector(
          onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
          child: MaterialApp(
            navigatorKey: widget.navigatorKey,
            title: AppStrings.appName,
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: themeProvider.themeMode,
            initialRoute: AppRouter.initialRoute,
            onGenerateRoute: AppRouter.onGenerateRoute,
            navigatorObservers: [
              if (AnalyticsService.instance.isInitialized) PosthogObserver(),
            ],
          ),
        );
      },
    );
  }
}