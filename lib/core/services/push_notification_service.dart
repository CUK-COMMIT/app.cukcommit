import 'dart:convert';

import 'package:cuk_commit/core/routes/route_names.dart';
import 'package:cuk_commit/features/matching/screens/like_preview_screen.dart';
import 'package:cuk_commit/features/notifications/repositories/notification_repository.dart';
import 'package:cuk_commit/features/profile/screens/shared_profile_loader_screen.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Top-level background handler required by `firebase_messaging`.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (kDebugMode) {
    debugPrint('FCM background message: ${message.messageId}');
  }
}

/// Centralized notification receiver & router for foreground, background,
/// and terminated app states, plus FCM token syncing to `user_push_tokens`.
class PushNotificationService {
  PushNotificationService._();

  static final PushNotificationService instance = PushNotificationService._();

  static const AndroidNotificationChannel _highImportanceChannel =
      AndroidNotificationChannel(
    'high_importance_channel',
    'High Importance Notifications',
    description: 'Notifications for messages, matches, likes, and updates.',
    importance: Importance.high,
    playSound: true,
  );

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  GlobalKey<NavigatorState>? _navigatorKey;
  Map<String, dynamic>? _pendingData;
  bool _initialized = false;
  bool _permissionRequested = false;

  bool get hasPendingNavigation => _pendingData != null;

  /// Requests OS notification permission once (called after the user reaches
  /// the Discover screen rather than on cold app start) and syncs the FCM token.
  Future<void> requestNotificationPermission() async {
    if (_permissionRequested) return;
    _permissionRequested = true;
    try {
      await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      await syncToken();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('PushNotificationService.requestPermission error: $e');
      }
    }
  }

  Future<void> initialize(GlobalKey<NavigatorState> navigatorKey) async {
    if (_initialized) return;
    _initialized = true;
    _navigatorKey = navigatorKey;

    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    // 1. Initialize flutter_local_notifications (for foreground tray + taps)
    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings();
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localNotifications.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: (response) {
        final raw = response.payload;
        if (raw == null || raw.isEmpty) return;
        try {
          final data = jsonDecode(raw) as Map<String, dynamic>;
          handleNotificationData(data);
        } catch (e) {
          if (kDebugMode) debugPrint('Notification payload decode error: $e');
        }
      },
    );

    // 3. Create Android high-importance channel matching Edge Function
    await _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_highImportanceChannel);

    // 4. Foreground push -> show local notification so user can see & tap it
    FirebaseMessaging.onMessage.listen(_showForegroundNotification);

    // 5. Background push tap
    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      handleNotificationData(message.data);
    });

    // 6. Terminated push tap (buffered until AuthGate mounts MainShell)
    final initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) {
      _pendingData = initialMessage.data;
    } else {
      // Also handle cold start from a local notification tap
      final launchDetails =
          await _localNotifications.getNotificationAppLaunchDetails();
      if (launchDetails?.didNotificationLaunchApp == true) {
        final rawPayload = launchDetails?.notificationResponse?.payload;
        if (rawPayload != null && rawPayload.isNotEmpty) {
          try {
            _pendingData = jsonDecode(rawPayload) as Map<String, dynamic>;
          } catch (e) {
            if (kDebugMode) {
              debugPrint('Local notification launch payload decode error: $e');
            }
          }
        }
      }
    }

    // 7. Token refresh sync
    _messaging.onTokenRefresh.listen(syncToken);

    // Sync immediately if already signed in
    await syncToken();
  }

  /// Call once the initial route (e.g. Splash -> AuthGate -> MainShell) is
  /// settled so terminated-app notification taps push cleanly on top of the
  /// home stack without racing Navigator locks.
  void flushPendingNavigation() {
    final data = _pendingData;
    if (data == null) return;
    _pendingData = null;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(milliseconds: 250), () {
        handleNotificationData(data);
      });
    });
  }

  Future<void> syncToken([String? token]) async {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) return;

      final fcmToken = token ?? await _messaging.getToken();
      if (fcmToken == null || fcmToken.isEmpty) return;

      await Supabase.instance.client.from('user_push_tokens').upsert({
        'user_id': user.id,
        'fcm_token': fcmToken,
        'updated_at': DateTime.now().toIso8601String(),
      });

      if (kDebugMode) debugPrint('PushNotificationService: FCM token synced');
    } catch (e) {
      if (kDebugMode) debugPrint('PushNotificationService.syncToken error: $e');
    }
  }

  Future<void> _showForegroundNotification(RemoteMessage message) async {
    final notification = message.notification;
    final title = notification?.title ?? message.data['title']?.toString();
    final body = notification?.body ?? message.data['body']?.toString();

    if (title == null && body == null) return;

    await _localNotifications.show(
      id: message.hashCode,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _highImportanceChannel.id,
          _highImportanceChannel.name,
          channelDescription: _highImportanceChannel.description,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: const DarwinNotificationDetails(),
      ),
      payload: jsonEncode(message.data),
    );
  }

  Future<void> handleNotificationData(Map<String, dynamic> data) async {
    if (kDebugMode) debugPrint('PushNotificationService tap data: $data');

    final session = Supabase.instance.client.auth.currentSession;
    if (session == null) return;

    // Wait briefly if navigator isn't mounted yet (cold start)
    NavigatorState? nav = _navigatorKey?.currentState;
    int retries = 0;
    while ((nav == null || !nav.mounted) && retries < 10) {
      await Future.delayed(const Duration(milliseconds: 200));
      nav = _navigatorKey?.currentState;
      retries++;
    }
    if (nav == null || !nav.mounted) return;

    final type = data['type']?.toString();
    final route = data['route']?.toString();
    final chatId = data['chat_id']?.toString();
    final otherId = data['other_id']?.toString();
    final notificationId = data['notification_id']?.toString();

    try {
      if ((route == '/like-preview' || type == 'like') &&
          otherId != null &&
          otherId.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final currentNav = _navigatorKey?.currentState;
          if (currentNav == null || !currentNav.mounted) return;
          currentNav.push(
            MaterialPageRoute(
              builder: (_) => LikePreviewScreen(
                likerUserId: otherId,
                notificationId: notificationId,
              ),
            ),
          );
        });
      } else if (route == '/chat' && chatId != null && chatId.isNotEmpty) {
        final room = await NotificationRepository().getChatRoomById(chatId);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final currentNav = _navigatorKey?.currentState;
          if (currentNav == null || !currentNav.mounted) return;
          if (room != null) {
            currentNav.pushNamed(RouteNames.chat, arguments: room);
          } else {
            currentNav.pushNamed(RouteNames.messages);
          }
        });
      } else if (route == '/match-preview' &&
          otherId != null &&
          otherId.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final currentNav = _navigatorKey?.currentState;
          if (currentNav == null || !currentNav.mounted) return;
          currentNav.push(
            MaterialPageRoute(
              builder: (_) => SharedProfileLoaderScreen(userId: otherId),
            ),
          );
        });
      } else if (route == '/discover') {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final currentNav = _navigatorKey?.currentState;
          if (currentNav == null || !currentNav.mounted) return;
          currentNav.pushNamed(RouteNames.discover);
        });
      } else if (route == '/updates') {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final currentNav = _navigatorKey?.currentState;
          if (currentNav == null || !currentNav.mounted) return;
          currentNav.pushNamed(RouteNames.updates);
        });
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final currentNav = _navigatorKey?.currentState;
          if (currentNav == null || !currentNav.mounted) return;
          currentNav.pushNamed(RouteNames.notifications);
        });
      }
    } catch (e) {
      if (kDebugMode) debugPrint('handleNotificationData error: $e');
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final currentNav = _navigatorKey?.currentState;
        if (currentNav == null || !currentNav.mounted) return;
        currentNav.pushNamed(RouteNames.notifications);
      });
    }
  }
}
