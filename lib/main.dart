// main.dart
import 'package:cuk_commit/core/utils/network_safe.dart';
import 'package:cuk_commit/features/chat/providers/chat_provider.dart';
import 'package:cuk_commit/features/chat/repositories/chat_repository.dart';
import 'package:cuk_commit/features/icebreaker/providers/icebreaker_provider.dart';
import 'package:cuk_commit/features/icebreaker/repositories/icebreaker_repository.dart';
import 'package:cuk_commit/features/notifications/providers/notification_provider.dart';
import 'package:cuk_commit/features/notifications/repositories/notification_repository.dart';
import 'package:cuk_commit/firebase_options.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:cuk_commit/app.dart';
import 'package:cuk_commit/core/providers/theme_provider.dart';
import 'package:cuk_commit/core/routes/route_names.dart';
import 'package:cuk_commit/features/matching/providers/matching_provider.dart';
import 'package:cuk_commit/features/matching/repositories/matching_repository.dart';
import 'package:cuk_commit/features/onboarding/providers/onboarding_provider.dart';
import 'package:cuk_commit/features/onboarding/repositories/onboarding_repository.dart';
import 'package:cuk_commit/features/profile/providers/profile_provider.dart';
import 'package:cuk_commit/features/profile/repositories/profile_repository.dart';
// import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  
  FirebaseMessaging.onBackgroundMessage(_firebaseBackgroundHandler);

  // // Optional: SharedPreferences debug init
  // try {
  //   final prefs = await SharedPreferences.getInstance();
  //   final hasWelcomeKey = prefs.containsKey('welcome_screen_seen');
  //   final welcomeValue = prefs.getBool('welcome_screen_seen') ?? false;

  //   debugPrint(
  //     'SharedPreferences initialized. Welcome screen seen: $hasWelcomeKey, Value: $welcomeValue',
  //   );
  // } catch (e) {
  //   debugPrint('Error initializing SharedPreferences: $e');
  // }

  // ===========================
  // Supabase Init (FULL SWITCH)
  // ===========================

  // Use dart-define so keys aren't hardcoded in repo
  await dotenv.load(fileName: ".env");

  final supabaseUrl = dotenv.env["SUPABASE_URL"] ?? "";
  final supabaseAnonKey = dotenv.env["SUPABASE_ANON_KEY"] ?? "";

  if (supabaseUrl.isEmpty || supabaseAnonKey.isEmpty) {
    throw Exception(
      "Supabase env missing. Provide SUPABASE_URL and SUPABASE_ANON_KEY using --dart-define",
    );
  }

  await safeApi(() async {
    await Supabase.initialize(
      url: supabaseUrl,
      anonKey: supabaseAnonKey,
      debug: false,
    );
  });

  // Global navigator key for programmatic navigation
  // final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  // safeApi(() async {
    Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      final event = data.event;
      final session = data.session;

      debugPrint("Auth event: $event");

      if (event == AuthChangeEvent.passwordRecovery) {
        // Password recovery link clicked - session is created but user should reset password
        debugPrint(
          "PASSWORD RECOVERY event detected - navigating to reset password screen",
        );

        // Use navigator key to programmatically navigate to reset password screen
        Future.delayed(const Duration(milliseconds: 500), () {
          navigatorKey.currentState?.pushNamedAndRemoveUntil(
            RouteNames.resetPassword,
            (route) => false,
          );
        });
      } else if (event == AuthChangeEvent.signedIn && session != null) {
        // user verified / signed in
        debugPrint("SIGNED IN");
      }
    });
  // });

  void handleNotificationNavigation(Map<String, dynamic> data) {
    Future.delayed(const Duration(milliseconds: 500), () {
      final route = data['route'];

      if (route == '/chat') {
        navigatorKey.currentState?.pushNamed(
          RouteNames.chat,
          arguments: data['chat_id'],
        );
      } else if (route == '/discover') {
        navigatorKey.currentState?.pushNamed(RouteNames.discover);
      } else if (route == '/match-preview') {
        navigatorKey.currentState?.pushNamed(
          RouteNames.matchDetails,
          arguments: data['other_id'],
        );
      } else {
        navigatorKey.currentState?.pushNamed(RouteNames.messages);
      }
    });
  }

  // App in background → opened via notification
  FirebaseMessaging.onMessageOpenedApp.listen((message) {
    handleNotificationNavigation(message.data);
  });

  // App was terminated → opened via notification
  FirebaseMessaging.instance.getInitialMessage().then((message) {
    if (message != null) {
      handleNotificationNavigation(message.data);
    }
  });


  final onboardingRepository = OnboardingRepository();
  final matchingRepository = MatchingRepository();
  final profileRepository = ProfileRepository();
  final chatRepository = ChatRepository();
  final icebreakerRepository = IcebreakerRepository();
  final notificationRepository = NotificationRepository();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => MatchingProvider(repo: matchingRepository),
        ),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(
          create: (_) => OnboardingProvider(repository: onboardingRepository),
        ),
        ChangeNotifierProvider(
          create: (_) => ProfileProvider(repository: profileRepository),
        ),
        ChangeNotifierProvider(
          create: (_) => ChatProvider(repository: chatRepository),
        ),
        ChangeNotifierProvider(
          create: (_) => IcebreakerProvider(repository: icebreakerRepository),
        ),
        ChangeNotifierProvider(
          create: (_) =>
              NotificationProvider(repository: notificationRepository),
        ),
      ],
      child: App(navigatorKey: navigatorKey),
    ),
  );
}

Future<void> _firebaseBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}
