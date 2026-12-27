import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:posthog_flutter/posthog_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Centralized PostHog analytics service for tracking DAU/MAU, retention,
/// onboarding funnels, and product events.
class AnalyticsService {
  AnalyticsService._();

  static final AnalyticsService instance = AnalyticsService._();

  bool _initialized = false;
  bool get isInitialized => _initialized;

  /// Initializes PostHog from `.env` (`POSTHOG_API_KEY` and optional
  /// `POSTHOG_HOST`, defaulting to US Cloud).
  ///
  /// Safely no-ops if `POSTHOG_API_KEY` is not yet configured so local builds
  /// keep working without crashing.
  Future<void> initialize() async {
    if (_initialized) return;

    final apiKey = dotenv.env['POSTHOG_API_KEY']?.trim();
    if (apiKey == null || apiKey.isEmpty) {
      debugPrint(
        'AnalyticsService: POSTHOG_API_KEY not set in .env; PostHog disabled.',
      );
      return;
    }

    final host = dotenv.env['POSTHOG_HOST']?.trim();
    final config = PostHogConfig(apiKey)
      ..host = (host != null && host.isNotEmpty)
          ? host
          : 'https://us.i.posthog.com'
      ..debug = kDebugMode
      ..captureApplicationLifecycleEvents = true;

    // Enable automatic Error Tracking (Flutter, Dart async, isolates, native)
    config.errorTrackingConfig.captureFlutterErrors = true;
    config.errorTrackingConfig.capturePlatformDispatcherErrors = true;
    config.errorTrackingConfig.captureIsolateErrors = true;
    config.errorTrackingConfig.captureNativeExceptions = true;
    config.errorTrackingConfig.captureSilentFlutterErrors = false;

    try {
      await Posthog().setup(config);
      _initialized = true;
    } catch (e) {
      debugPrint('AnalyticsService: PostHog setup failed: $e');
    }
  }

  Future<void> identifyUser(User user) async {
    if (!_initialized) return;
    try {
      final props = <String, Object>{
        if (user.email != null) 'email': user.email!,
        if (user.userMetadata?['name'] is String)
          'name': user.userMetadata!['name'] as String,
      };
      await Posthog().identify(
        userId: user.id,
        userProperties: props,
      );
    } catch (e) {
      debugPrint('AnalyticsService.identifyUser failed: $e');
    }
  }

  Future<void> reset() async {
    if (!_initialized) return;
    try {
      await Posthog().reset();
    } catch (e) {
      debugPrint('AnalyticsService.reset failed: $e');
    }
  }

  Future<void> capture(
    String eventName, {
    Map<String, Object>? properties,
  }) async {
    if (!_initialized) return;
    try {
      await Posthog().capture(
        eventName: eventName,
        properties: properties,
      );
    } catch (e) {
      debugPrint('AnalyticsService.capture($eventName) failed: $e');
    }
  }

  /// Manually report a caught exception to PostHog Error Tracking.
  Future<void> captureException(
    Object error, {
    StackTrace? stackTrace,
    Map<String, Object>? properties,
  }) async {
    if (!_initialized) return;
    try {
      await Posthog().captureException(
        error: error,
        stackTrace: stackTrace,
        properties: properties,
      );
    } catch (e) {
      debugPrint('AnalyticsService.captureException failed: $e');
    }
  }

  // Convenience helpers for core auth & growth funnels
  Future<void> trackLogin({required String method}) =>
      capture('user_logged_in', properties: {'method': method});

  Future<void> trackSignUp({required String method}) =>
      capture('user_signed_up', properties: {'method': method});

  Future<void> trackSignOut() => capture('user_signed_out');

  Future<void> trackOnboardingStep(int step) =>
      capture('onboarding_step_viewed', properties: {'step': step});

  Future<void> trackOnboardingCompleted() => capture('onboarding_completed');
}
