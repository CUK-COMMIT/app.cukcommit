import 'package:cuk_commit/features/confessions/screens/confessions_screen.dart';
import 'package:cuk_commit/features/chat/models/chat_room.dart';
import 'package:cuk_commit/features/chat/screens/chat_list_screen.dart';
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
import 'package:cuk_commit/features/profile/screens/settings_screen.dart';
import 'package:cuk_commit/features/updates/screens/updates_screen.dart';
import 'package:flutter/material.dart';
import 'package:cuk_commit/core/routes/route_names.dart';
import 'package:cuk_commit/auth_gate.dart';
import 'package:cuk_commit/features/auth/screens/forget_password_screen.dart';
import 'package:cuk_commit/features/auth/screens/login_screen.dart';
import 'package:cuk_commit/features/auth/screens/registeration_screen.dart';
import 'package:cuk_commit/features/auth/screens/reset_password_screen.dart';
import 'package:cuk_commit/features/auth/screens/verification_screen.dart';
import 'package:cuk_commit/features/matching/screens/discover_screen.dart';
import 'package:cuk_commit/features/onboarding/screens/interests_screen.dart';
import 'package:cuk_commit/features/onboarding/screens/photo_upload_screen.dart';
import 'package:cuk_commit/features/onboarding/screens/profile_setup_screen.dart';
import 'package:cuk_commit/features/onboarding/screens/welcome_screen.dart';
import 'package:cuk_commit/features/splash/screens/splash_screen.dart';

class AppRouter {
  static String get initialRoute => RouteNames.splash;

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

      // Main screen
      case RouteNames.discover:
        return MaterialPageRoute(builder: (_) => const DiscoverScreen());

      case RouteNames.matchDetails:
        final args = settings.arguments as Map<String, dynamic>?;
        final MatchResult match = args?['match'] as MatchResult;
        final bool fromChatRoom = args?['fromChatRoom'] as bool? ?? false;
        return MaterialPageRoute(
          builder: (_) => MatchDetailsScreen(
            match: match,
            fromChatRoom: fromChatRoom,
          ),
        );

      case RouteNames.matchList:
        return MaterialPageRoute(builder: (_) => const MatchesScreen());

      case RouteNames.messages:
        return MaterialPageRoute(builder: (_) => const ChatListScreen());

      case RouteNames.chat:
        final ChatRoom chatRoom = settings.arguments as ChatRoom;
        return MaterialPageRoute(
          builder: (_) => ChatScreen(chatRoom: chatRoom),
        );

      case RouteNames.matchPreview:
        final MatchResult match = settings.arguments as MatchResult;
        return MaterialPageRoute(
          builder: (_) => MatchPreviewScreen(match: match),
        );

      case RouteNames.confessions:
        return MaterialPageRoute(builder: (_) => const ConfessionsScreen());

      case RouteNames.profile:
        return MaterialPageRoute(builder: (_) => const ProfileScreen());

      case RouteNames.settings:
        return MaterialPageRoute(builder: (_) => const SettingsScreen());

      case RouteNames.editProfile:
        return MaterialPageRoute(builder: (_) => const EditProfileScreen());

      case RouteNames.premium:
        return MaterialPageRoute(builder: (_) => const PremiumScreen());

      case RouteNames.exclusiveContent:
        return MaterialPageRoute(
          builder: (_) => const ExclusiveContentScreen(),
        );

      case RouteNames.notifications:
        return MaterialPageRoute(builder: (_) => const NotificationsScreen());

      case RouteNames.updates:
        return MaterialPageRoute(builder: (_) => const UpdatesScreen());

      case RouteNames.icebreakers:
        return MaterialPageRoute(builder: (_) => const IcebreakerListScreen());

      case RouteNames.icebreakerDetail:
        final Icebreaker icebreaker = settings.arguments as Icebreaker;
        return MaterialPageRoute(
          builder: (_) => IcebreakerDetailScreen(icebreaker: icebreaker),
        );

      default:
        //  IMPORTANT: never show "No route defined" for deep links
        // fallback to AuthGate for safety
        return MaterialPageRoute(builder: (_) => const AuthGate());
    }
  }
}
