import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists lightweight local flags such as whether the first-install
/// tutorial has been completed.
class PreferencesService {
  PreferencesService._();

  static const String _hasSeenTutorialKey = 'has_seen_tutorial';

  static Future<bool> hasSeenTutorial() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_hasSeenTutorialKey) ?? false;
    } catch (e) {
      debugPrint('PreferencesService.hasSeenTutorial error: $e');
      return false;
    }
  }

  static Future<void> setTutorialSeen() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_hasSeenTutorialKey, true);
    } catch (e) {
      debugPrint('PreferencesService.setTutorialSeen error: $e');
    }
  }

  static Future<void> resetTutorialSeen() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_hasSeenTutorialKey, false);
    } catch (e) {
      debugPrint('PreferencesService.resetTutorialSeen error: $e');
    }
  }
}
