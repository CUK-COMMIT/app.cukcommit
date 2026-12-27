import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:cuk_commit/features/games/word_game/word_game_screen.dart';
import 'package:cuk_commit/features/profile/screens/shared_profile_loader_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Listens for incoming share links:
///   - `https://cuk-commit.vercel.app/p?id=<user_id>`
///   - `com.app.cukcommit://profile?id=<user_id>`
///   - `https://cuk-commit.vercel.app/playgamesparkword`
///   - `com.app.cukcommit://playgamesparkword`
///
/// Works reliably even when `MainActivity.getInitialRoute()` forces `"/"`.
class DeepLinkService {
  DeepLinkService._();

  static final DeepLinkService instance = DeepLinkService._();

  final AppLinks _appLinks = AppLinks();
  GlobalKey<NavigatorState>? _navigatorKey;
  StreamSubscription<Uri>? _sub;
  String? _pendingProfileId;
  bool _pendingSparkWord = false;
  bool _initialized = false;

  bool get hasPendingProfileLink =>
      _pendingProfileId != null || _pendingSparkWord;

  Future<void> initialize(GlobalKey<NavigatorState> navigatorKey) async {
    if (_initialized) return;
    _initialized = true;
    _navigatorKey = navigatorKey;

    try {
      final initialUri = await _appLinks.getInitialLink();
      if (initialUri != null) {
        if (_isSparkWordLink(initialUri)) {
          _pendingSparkWord = true;
        } else {
          final profileId = _extractProfileId(initialUri);
          if (profileId != null) {
            _pendingProfileId = profileId;
          }
        }
      }
    } catch (e) {
      if (kDebugMode) debugPrint('DeepLinkService.getInitialLink error: $e');
    }

    _sub = _appLinks.uriLinkStream.listen(
      (uri) {
        if (_isSparkWordLink(uri)) {
          _openSparkWord();
          return;
        }
        final profileId = _extractProfileId(uri);
        if (profileId != null) {
          _openSharedProfile(profileId);
        }
      },
      onError: (e) {
        if (kDebugMode) debugPrint('DeepLinkService.uriLinkStream error: $e');
      },
    );
  }

  bool _isSparkWordLink(Uri uri) {
    final isCustomScheme =
        uri.scheme == 'com.app.cukcommit' && uri.host == 'playgamesparkword';
    final isHttps = uri.host == 'cuk-commit.vercel.app' &&
        (uri.path == '/playgamesparkword' ||
            uri.path.startsWith('/playgamesparkword/'));
    return isCustomScheme || isHttps;
  }

  String? _extractProfileId(Uri uri) {
    final id = uri.queryParameters['id']?.trim();
    if (id == null || id.isEmpty) return null;

    final isCustomScheme =
        uri.scheme == 'com.app.cukcommit' && uri.host == 'profile';
    final isHttpsProfile = uri.host == 'cuk-commit.vercel.app' &&
        (uri.path == '/p' ||
            uri.path.startsWith('/p/') ||
            uri.path == '/profile');

    if (isCustomScheme || isHttpsProfile) {
      return id;
    }
    return null;
  }

  /// Flushes a cold-start deep link after AuthGate mounts MainShell.
  void flushPendingProfileLink() {
    if (_pendingSparkWord) {
      _pendingSparkWord = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Future.delayed(const Duration(milliseconds: 250), _openSparkWord);
      });
      return;
    }

    final id = _pendingProfileId;
    if (id == null) return;
    _pendingProfileId = null;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(milliseconds: 250), () {
        _openSharedProfile(id);
      });
    });
  }

  Future<void> _openSparkWord() async {
    final session = Supabase.instance.client.auth.currentSession;
    if (session == null) {
      _pendingSparkWord = true;
      return;
    }

    NavigatorState? nav = _navigatorKey?.currentState;
    int retries = 0;
    while ((nav == null || !nav.mounted) && retries < 10) {
      await Future.delayed(const Duration(milliseconds: 200));
      nav = _navigatorKey?.currentState;
      retries++;
    }
    if (nav == null || !nav.mounted) {
      _pendingSparkWord = true;
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final currentNav = _navigatorKey?.currentState;
      if (currentNav == null || !currentNav.mounted) return;
      currentNav.push(
        MaterialPageRoute(builder: (_) => const WordGameScreen()),
      );
    });
  }

  Future<void> _openSharedProfile(String userId) async {
    final session = Supabase.instance.client.auth.currentSession;
    if (session == null) {
      // Save it so after login/AuthGate completes we open it
      _pendingProfileId = userId;
      return;
    }

    NavigatorState? nav = _navigatorKey?.currentState;
    int retries = 0;
    while ((nav == null || !nav.mounted) && retries < 10) {
      await Future.delayed(const Duration(milliseconds: 200));
      nav = _navigatorKey?.currentState;
      retries++;
    }
    if (nav == null || !nav.mounted) {
      _pendingProfileId = userId;
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final currentNav = _navigatorKey?.currentState;
      if (currentNav == null || !currentNav.mounted) return;
      currentNav.push(
        MaterialPageRoute(
          builder: (_) => SharedProfileLoaderScreen(userId: userId),
        ),
      );
    });
  }

  void dispose() {
    _sub?.cancel();
    _sub = null;
    _initialized = false;
  }
}
