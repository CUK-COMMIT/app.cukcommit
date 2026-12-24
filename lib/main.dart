import 'package:cuk_commit/core/services/analytics_service.dart';
import 'package:cuk_commit/core/utils/network_safe.dart';
import 'package:cuk_commit/features/chat/providers/chat_provider.dart';
import 'package:cuk_commit/features/chat/repositories/chat_repository.dart';
import 'package:cuk_commit/features/confessions/providers/confession_provider.dart';
import 'package:cuk_commit/features/confessions/repositories/confession_repository.dart';
import 'package:cuk_commit/features/icebreaker/providers/icebreaker_provider.dart';
import 'package:cuk_commit/features/icebreaker/repositories/icebreaker_repository.dart';
import 'package:cuk_commit/features/notifications/providers/notification_provider.dart';
import 'package:cuk_commit/features/notifications/repositories/notification_repository.dart';
import 'package:cuk_commit/features/updates/providers/updates_provider.dart';
import 'package:cuk_commit/features/updates/repositories/updates_repository.dart';
import 'package:cuk_commit/firebase_options.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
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

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // print("APP START");

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  // print("Firebase initialized");

  await FirebaseMessaging.instance.requestPermission();
  // print("Permission: ${settings.authorizationStatus}");

  await dotenv.load(fileName: ".env");
  // print("Env loaded");

  await AnalyticsService.instance.initialize();

  await safeApi(() async {
    await Supabase.initialize(
      url: dotenv.env["SUPABASE_URL"]!,
      anonKey: dotenv.env["SUPABASE_ANON_KEY"]!,
      debug: false,
    );
  });
  // print("Supabase initialized");

  /// Token handling
  FirebaseMessaging.instance.onTokenRefresh.listen(_setFcmToken);

  Supabase.instance.client.auth.onAuthStateChange.listen((data) async {
    final user = data.session?.user;
    if (data.event == AuthChangeEvent.signedIn ||
        data.event == AuthChangeEvent.initialSession ||
        data.event == AuthChangeEvent.tokenRefreshed) {
      if (user != null) {
        await AnalyticsService.instance.identifyUser(user);
      }
    } else if (data.event == AuthChangeEvent.signedOut) {
      await AnalyticsService.instance.reset();
    }

    if (data.event == AuthChangeEvent.signedIn) {
      final token = await FirebaseMessaging.instance.getToken();
      // print("FCM TOKEN: $token");
      if (token != null) await _setFcmToken(token);
    }
  }); 


  /// Foreground message (system WON’T show tray notification)
  FirebaseMessaging.onMessage.listen((message) {
    // print("FOREGROUND MESSAGE");
    // print("Data: ${message.data}");
    // print("Notification: ${message.notification?.title}");
  });

  /// App opened from background via notification tap
  FirebaseMessaging.onMessageOpenedApp.listen((message) {
    // print("Opened from background");
    // handleNotificationNavigation(message.data, navigatorKey);
    handleNotificationTap(message, navigatorKey);
  });

  /// App opened from terminated via notification tap
  final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
  if (initialMessage != null) {
    // print("Opened from terminated");
    // handleNotificationNavigation(initialMessage.data, navigatorKey);
    handleNotificationTap(initialMessage, navigatorKey);
  }

  /// Auth listener
  Supabase.instance.client.auth.onAuthStateChange.listen((data) {
    // print("Auth event: ${data.event}");
    if (data.event == AuthChangeEvent.passwordRecovery) {
      Future.delayed(const Duration(milliseconds: 500), () {
        navigatorKey.currentState?.pushNamedAndRemoveUntil(
          RouteNames.resetPassword,
          (route) => false,
        );
      });
    }
  });

  final onboardingRepository = OnboardingRepository();
  final matchingRepository = MatchingRepository();
  final profileRepository = ProfileRepository();
  final chatRepository = ChatRepository();
  final icebreakerRepository = IcebreakerRepository();
  final notificationRepository = NotificationRepository();
  final updatesRepository = UpdatesRepository();
  final confessionRepository = ConfessionRepository();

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
        ChangeNotifierProvider(
          create: (_) => UpdatesProvider(repository: updatesRepository),
        ),
        ChangeNotifierProvider(
          create: (_) =>
              ConfessionProvider(repo: confessionRepository),
        ),
      ],
      child: App(navigatorKey: navigatorKey),
    ),
  );
}

Future<void> handleNotificationTap(RemoteMessage message, GlobalKey<NavigatorState> navigatorKey) async {
  if (kDebugMode) debugPrint("Handle Notifaication called! (main.dart)");
  final session = Supabase.instance.client.auth.currentSession;
  if (session == null) return;

  final data = message.data;
  if (kDebugMode) debugPrint("Data: $data");
  final route = data['route'];
  if (kDebugMode) debugPrint("Route: $route");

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
}


Future<void> _setFcmToken(String token) async {
  try {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;

    // DO NOT save token if user is logged out
    if (user == null) return;

    final repo = NotificationRepository();
    await repo.setFcmToken(token);
  } catch (e) {
    // swallow
    // print("Token save failed: $e");
  }
}
