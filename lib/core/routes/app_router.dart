import 'package:cuk_commit/features/chat/models/chat_room.dart';
import 'package:cuk_commit/features/chat/screens/chat_screen.dart';
import 'package:cuk_commit/features/chat/screens/match_preview_screen.dart';
import 'package:cuk_commit/features/icebreaker/models/icebreaker.dart';
import 'package:cuk_commit/features/icebreaker/screens/icebreaker_detail_screen.dart';
import 'package:cuk_commit/features/icebreaker/screens/icebreaker_list_screen.dart';
import 'package:cuk_commit/features/matching/models/match_result.dart';
import 'package:cuk_commit/features/matching/screens/match_details_screen.dart';
import 'package:cuk_commit/features/matching/screens/matches_screen.dart';
import 'package:cuk_commit/features/notifications/screens/notifications_screen.dart';
import 'package:cuk_commit/features/onboarding/screens/student_verification_screen.dart';
import 'package:cuk_commit/features/profile/screens/edit_profile_screen.dart';
import 'package:cuk_commit/features/profile/screens/exclusive_content_screen.dart';
import 'package:cuk_commit/features/profile/screens/premium_screen.dart';
import 'package:cuk_commit/features/profile/screens/profile_screen.dart';
import 'package:cuk_commit/features/profile/screens/shared_profile_loader_screen.dart';
import 'package:cuk_commit/features/updates/screens/updates_screen.dart';
import 'package:cuk_commit/shared/layout/main_shell.dart';
import 'package:flutter/material.dart';
import 'package:cuk_commit/core/routes/route_names.dart';
import 'package:cuk_commit/auth_gate.dart';
import 'package:cuk_commit/features/auth/screens/forget_password_screen.dart';
import 'package:cuk_commit/features/auth/screens/login_screen.dart';
import 'package:cuk_commit/features/auth/screens/registeration_screen.dart';
import 'package:cuk_commit/features/auth/screens/reset_password_screen.dart';
import 'package:cuk_commit/features/auth/screens/verification_screen.dart';
import 'package:cuk_commit/features/onboarding/screens/app_tutorial_screen.dart';
import 'package:cuk_commit/features/onboarding/screens/interests_screen.dart';
import 'package:cuk_commit/features/onboarding/screens/photo_upload_screen.dart';
import 'package:cuk_commit/features/onboarding/screens/profile_setup_screen.dart';
import 'package:cuk_commit/features/onboarding/screens/welcome_screen.dart';
import 'package:cuk_commit/features/splash/screens/splash_screen.dart';

class AppRouter {
  static String get initialRoute => RouteNames.splash;

  /// Fast, smooth fade+slide transition for secondary screens.
  static Route<T> _smoothRoute<T>(Widget page, {RouteSettings? settings}) {
    return PageRouteBuilder<T>(
      settings: settings,
      transitionDuration: const Duration(milliseconds: 210),
      reverseTransitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0.04, 0),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  /// Instant fade transition for top-level tab shell entries.
  static Route<T> _shellRoute<T>(int initialIndex, {RouteSettings? settings}) {
    return PageRouteBuilder<T>(
      settings: settings,
      transitionDuration: const Duration(milliseconds: 150),
      reverseTransitionDuration: const Duration(milliseconds: 150),
      pageBuilder: (context, animation, secondaryAnimation) =>
          MainShell(initialIndex: initialIndex),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        return FadeTransition(opacity: animation, child: child);
      },
    );
  }

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    final rawName = settings.name ?? '';
    final uri = Uri.tryParse(rawName);

    //  if deep link opened app like "/?code=..."
    final routeName = uri?.path ?? rawName;

    //  handle callback errors (otp_expired etc.)
    if (uri != null &&
        (uri.queryParameters.containsKey("error") ||
            uri.fragment.contains("error="))) {
      // debugPrint(
      //   "Auth error: ${uri.fragment}\n${uri.queryParameters}\nIn app router",
      // );
      return MaterialPageRoute(builder: (_) => const LoginScreen());
    }

    // Handle shareable profile links:
    //   com.app.cukcommit://profile?id=<uid>
    //   https://cuk-commit.vercel.app/p?id=<uid>
    final sharedProfileId = uri?.queryParameters['id']?.trim();
    if (uri != null &&
        sharedProfileId != null &&
        sharedProfileId.isNotEmpty &&
        (uri.host == 'profile' || routeName == '/p' || routeName == '/profile')) {
      return _smoothRoute(
        SharedProfileLoaderScreen(userId: sharedProfileId),
        settings: settings,
      );
    }

    //  handle Supabase confirmation/recovery callback
    // ex: /?code=...  OR /login-callback?code=...
    if (uri != null &&
        (uri.queryParameters.containsKey("token") ||
            uri.fragment.contains("access_token"))) {
      // debugPrint("Deep link received: ${settings.name}");
      // debugPrint("URI host: ${uri.host}, path: ${uri.path}");
      // debugPrint("Query params: ${uri.queryParameters}");
      // debugPrint("Fragment: ${uri.fragment}");

      // Check if this is a password recovery link (type=recovery)
      // Supabase may send type in query params or in the fragment
      final typeFromQuery = uri.queryParameters['type'];
      final typeFromFragment = uri.fragment.contains('type=recovery')
          ? 'recovery'
          : null;
      final type = typeFromQuery ?? typeFromFragment;

      // debugPrint("Detected type: $type");

      if (type == 'recovery' ||
          uri.host == 'reset-password' ||
          uri.path.contains('reset-password')) {
        // debugPrint(
        //   "Password recovery link detected, routing to ResetPasswordScreen",
        // );
        return MaterialPageRoute(builder: (_) => const ResetPasswordScreen());
      }

      // For email confirmation or other auth callbacks
      // debugPrint("Non-recovery auth callback, routing to AuthGate");
      return MaterialPageRoute(builder: (_) => const AuthGate());
    }

    switch (routeName) {
      case RouteNames.splash:
        return MaterialPageRoute(builder: (_) => const SplashScreen());

      case RouteNames.tutorial:
        final args = settings.arguments as Map<String, dynamic>?;
        final fromSettings = args?['fromSettings'] as bool? ?? false;
        return _smoothRoute(
          AppTutorialScreen(fromSettings: fromSettings),
          settings: settings,
        );

      case RouteNames.welcome:
        return MaterialPageRoute(builder: (_) => const WelcomeScreen());

      case RouteNames.authGate:
        return MaterialPageRoute(builder: (_) => const AuthGate());

      // Auth screens
      case RouteNames.resetPassword:
        return MaterialPageRoute(builder: (_) => const ResetPasswordScreen());

      case RouteNames.login:
        return MaterialPageRoute(builder: (_) => const LoginScreen());

      case RouteNames.signup:
        return MaterialPageRoute(builder: (_) => const RegisterationScreen());

      case RouteNames.forgotPassword:
        return MaterialPageRoute(builder: (_) => const ForgetPasswordScreen());

      case RouteNames.verification:
        final email = settings.arguments as String?;
        return MaterialPageRoute(
          builder: (_) => VerificationScreen(email: email),
        );

      // Onboarding screens
      case RouteNames.onboarding:
        return MaterialPageRoute(builder: (_) => const ProfileSetupScreen());

      case RouteNames.photoUpload:
        final args = settings.arguments as Map<String, dynamic>?;
        final fromSettings = args?['fromSettings'] as bool? ?? false;
        return MaterialPageRoute(
          builder: (_) => PhotoUploadScreen(fromSettings: fromSettings),
        );

      case RouteNames.interests:
        final args = settings.arguments as Map<String, dynamic>?;
        final fromSettings = args?['fromSettings'] as bool? ?? false;
        return MaterialPageRoute(
          builder: (_) => InterestsScreen(fromSettings: fromSettings),
        );

      case RouteNames.studentVerification:
        return MaterialPageRoute(
          builder: (_) => const StudentVerificationScreen(),
        );

      // Main screen (persistent IndexedStack shell)
      case RouteNames.discover:
        return _shellRoute(0, settings: settings);

      case RouteNames.matchDetails:
        final args = settings.arguments as Map<String, dynamic>?;
        final MatchResult match = args?['match'] as MatchResult;
        final bool fromChatRoom = args?['fromChatRoom'] as bool? ?? false;
        final String? roomId = args?['roomId'] as String?;
        return _smoothRoute(
          MatchDetailsScreen(
            match: match,
            fromChatRoom: fromChatRoom,
            roomId: roomId,
          ),
          settings: settings,
        );

      case RouteNames.matchList:
        return _smoothRoute(const MatchesScreen(), settings: settings);

      case RouteNames.messages:
        return _shellRoute(1, settings: settings);

      case RouteNames.chat:
        final args = settings.arguments;
        if (args is! ChatRoom) {
          return MaterialPageRoute(builder: (_) => const AuthGate());
        }
        return _smoothRoute(
          ChatScreen(chatRoom: args),
          settings: settings,
        );

      case RouteNames.matchPreview:
        final args = settings.arguments;
        if (args is! MatchResult) {
          return MaterialPageRoute(builder: (_) => const AuthGate());
        }
        return _smoothRoute(
          MatchPreviewScreen(match: args),
          settings: settings,
        );

      case RouteNames.confessions:
        return _shellRoute(2, settings: settings);

      case RouteNames.profile:
        return _smoothRoute(const ProfileScreen(), settings: settings);

      case RouteNames.settings:
        return _shellRoute(3, settings: settings);

      case RouteNames.editProfile:
        return _smoothRoute(const EditProfileScreen(), settings: settings);

      case RouteNames.premium:
        return _smoothRoute(const PremiumScreen(), settings: settings);

      case RouteNames.exclusiveContent:
        return _smoothRoute(
          const ExclusiveContentScreen(),
          settings: settings,
        );

      case RouteNames.notifications:
        return _smoothRoute(const NotificationsScreen(), settings: settings);

      case RouteNames.updates:
        return _smoothRoute(const UpdatesScreen(), settings: settings);

      case RouteNames.icebreakers:
        return _smoothRoute(const IcebreakerListScreen(), settings: settings);

      case RouteNames.icebreakerDetail:
        final Icebreaker icebreaker = settings.arguments as Icebreaker;
        return _smoothRoute(
          IcebreakerDetailScreen(icebreaker: icebreaker),
          settings: settings,
        );

      default:
        //  IMPORTANT: never show "No route defined" for deep links
        // fallback to AuthGate for safety
        return MaterialPageRoute(builder: (_) => const AuthGate());
    }
  }
}
