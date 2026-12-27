import 'dart:async';

import 'package:cuk_commit/features/onboarding/screens/interests_screen.dart';
import 'package:cuk_commit/features/onboarding/screens/photo_upload_screen.dart';
import 'package:cuk_commit/features/onboarding/screens/student_verification_screen.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cuk_commit/core/routes/route_names.dart';
import 'package:cuk_commit/core/services/deep_link_service.dart';
import 'package:cuk_commit/core/services/preferences_service.dart';
import 'package:cuk_commit/core/services/push_notification_service.dart';
import 'package:cuk_commit/features/auth/screens/login_screen.dart';
import 'package:cuk_commit/features/onboarding/screens/app_tutorial_screen.dart';
import 'package:cuk_commit/shared/layout/main_shell.dart';
import 'package:cuk_commit/features/onboarding/screens/profile_setup_screen.dart';
import 'package:cuk_commit/features/onboarding/repositories/onboarding_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final _repo = OnboardingRepository();

  bool _loading = true;
  String? _routeTo;
  late final StreamSubscription<AuthState> _sub;
  bool _fcmInitialized = false;

  @override
  void initState() {
    super.initState();

    _decide();

    _sub = Supabase.instance.client.auth.onAuthStateChange.listen((data) async {
      if (!mounted) return;

      if (data.session != null && !_fcmInitialized) {
        _fcmInitialized = true;

        WidgetsBinding.instance.addPostFrameCallback((_) async {
          await _setupFcm();
        });
      }

      if (data.event == AuthChangeEvent.passwordRecovery ||
          data.event == AuthChangeEvent.tokenRefreshed ||
          data.event == AuthChangeEvent.initialSession ||
          data.event == AuthChangeEvent.userUpdated) {
        return;
      }

      // If user is already inside the main app and receives a duplicate
      // signedIn event (e.g. app resume), don't reset their active screen.
      if (data.event == AuthChangeEvent.signedIn &&
          _routeTo == RouteNames.discover &&
          !_loading) {
        return;
      }

      setState(() => _loading = true);
      _decide();
    });
  }

  Future<void> _setupFcm() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;

    final token = await FirebaseMessaging.instance.getToken();
    if (token != null) {
      await Supabase.instance.client.from('user_push_tokens').upsert({
        'user_id': user.id,
        'fcm_token': token,
        'updated_at': DateTime.now().toIso8601String(),
      });
    }

    FirebaseMessaging.instance.onTokenRefresh.listen((newToken) async {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) return;

      await Supabase.instance.client.from('user_push_tokens').upsert({
        'user_id': user.id,
        'fcm_token': newToken,
        'updated_at': DateTime.now().toIso8601String(),
      });
    });
  }


  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }

  Future<void> registerFcmTokenIfNeeded() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;

    final token = await FirebaseMessaging.instance.getToken();
    if (kDebugMode) debugPrint("fcm token: $token");
    if (token == null) return;

    await Supabase.instance.client
        .from('user_push_tokens')
        .upsert({
          'user_id': user.id,
          'fcm_token': token,
          'updated_at': DateTime.now().toIso8601String(),
        });

    if (kDebugMode) debugPrint("FCM token saved to database");
  }


  Future<void> _decide() async {
    try {
      final session = Supabase.instance.client.auth.currentSession;

      if (session == null) {
        _routeTo = RouteNames.login;
      } else {
        final state = await _repo.getOnboardingState();

        if (state == null) {
          _routeTo = RouteNames.onboarding;
        } else {
          final bool done = (state["is_profile_completed"] ?? false) == true;
          final int step = (state["onboarding_step"] ?? 0) as int;

          if (done || step >= 4) {
            final seenTutorial = await PreferencesService.hasSeenTutorial();
            _routeTo = seenTutorial ? RouteNames.discover : RouteNames.tutorial;
          } else {
            // Resume onboarding
            if (step == 0) _routeTo = RouteNames.onboarding;
            if (step == 1) _routeTo = RouteNames.photoUpload;
            if (step == 2) _routeTo = RouteNames.interests;
            if (step == 3) _routeTo = RouteNames.studentVerification;
          }
        }
      }
    } catch (e) {
      // If there's an error (e.g., network error), check if user has a valid session
      // If they do, assume they completed onboarding and route to discover
      // This prevents logging out users when they open the app offline
      final session = Supabase.instance.client.auth.currentSession;

      if (session != null) {
        // User is logged in but we can't fetch onboarding state (likely offline)
        // Default to discover screen to keep them logged in
        debugPrint(
          "AuthGate: Error fetching onboarding state (likely offline), but user has valid session. Routing to discover.",
        );
        _routeTo = RouteNames.discover;
      } else {
        // No session, route to login
        _routeTo = RouteNames.login;
      }
    } finally {
      if (!mounted) return;
      setState(() => _loading = false);

      // Flush pending deep link or terminated-state notification tap only after
      // AuthGate has finished loading and switched to the main app shell.
      if (_routeTo == RouteNames.discover) {
        if (DeepLinkService.instance.hasPendingProfileLink) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              DeepLinkService.instance.flushPendingProfileLink();
            }
          });
        } else if (PushNotificationService.instance.hasPendingNavigation) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              PushNotificationService.instance.flushPendingNavigation();
            }
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      final isDarkMode = Theme.of(context).brightness == Brightness.dark;
      return Scaffold(
        backgroundColor: isDarkMode ? Colors.black : Colors.white,
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    switch (_routeTo) {
      case RouteNames.login:
        return const LoginScreen();

      case RouteNames.tutorial:
        return const AppTutorialScreen();

      case RouteNames.onboarding:
        return const ProfileSetupScreen();

      case RouteNames.photoUpload:
        return const PhotoUploadScreen();

      case RouteNames.interests:
        return const InterestsScreen();

      case RouteNames.studentVerification:
        return const StudentVerificationScreen();

      case RouteNames.discover:
        return const MainShell(initialIndex: 0);

      default:
        return const LoginScreen();
    }
  }
}
