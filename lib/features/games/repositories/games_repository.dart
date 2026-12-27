import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class GamesRepository {
  static const String _thisOrThatKey = 'this_or_that_answers_v1';

  Future<Map<String, String>> loadThisOrThatAnswers() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_thisOrThatKey);
    if (raw == null || raw.isEmpty) return {};

    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, v.toString()));
    } catch (_) {
      return {};
    }
  }

  Future<void> saveThisOrThatAnswer(String promptId, String choice) async {
    final prefs = await SharedPreferences.getInstance();
    final answers = await loadThisOrThatAnswers();
    answers[promptId] = choice;
    await prefs.setString(_thisOrThatKey, jsonEncode(answers));
  }

  /// Compares two answer maps and returns `(agreed, total)` over shared prompts.
  static ({int agreed, int total}) compareAnswers(
    Map<String, String> mine,
    Map<String, String> theirs,
  ) {
    int total = 0;
    int agreed = 0;
    for (final entry in mine.entries) {
      final other = theirs[entry.key];
      if (other != null) {
        total++;
        if (other == entry.value) agreed++;
      }
    }
    return (agreed: agreed, total: total);
  }
}
