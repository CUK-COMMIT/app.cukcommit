import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class WordGuess {
  final String word;
  final String marks; // g, y or x for each letter
  const WordGuess(this.word, this.marks);
}

class WordGame {
  final String day;
  final String status; // playing | won | lost
  final int streak;
  final String? answer;
  final List<WordGuess> guesses;

  const WordGame({
    required this.day,
    required this.status,
    required this.streak,
    required this.answer,
    required this.guesses,
  });

  static const String gameUrl =
      'https://cuk-commit.vercel.app/playgamesparkword';

  String shareText() {
    final score = status == 'won' ? '${guesses.length}/6' : 'X/6';
    final grid = guesses.map((g) {
      return g.marks.split('').map((m) {
        if (m == 'g') return '🟩';
        if (m == 'y') return '🟨';
        return '⬛';
      }).join();
    }).join('\n');
    return 'Spark Word ($day) $score\n$grid\nCan you beat it?\nPlay on CUK Commit: $gameUrl';
  }
}

class WordGameRepository {
  final SupabaseClient _client;
  WordGameRepository([SupabaseClient? client])
      : _client = client ?? Supabase.instance.client;

  String get _key => 'word_game_${_client.auth.currentUser?.id}';

  // India has no daylight saving, so a fixed offset is enough.
  String _today() => DateTime.now()
      .toUtc()
      .add(const Duration(hours: 5, minutes: 30))
      .toIso8601String()
      .substring(0, 10);

  Future<WordGame> load() async => _toGame(await _state());

  Future<WordGame> guess(String word) async {
    final s = await _state();
    final game = _toGame(s);
    if (game.status != 'playing') return game;

    final g = word.trim().toLowerCase();
    (s['guesses'] as List).add(g);

    if (g == s['word']) {
      final gap = s['lastWin'] == null
          ? null
          : DateTime.parse(s['day'])
              .difference(DateTime.parse(s['lastWin']))
              .inDays;
      s['streak'] = gap == 1 ? (s['streak'] as int) + 1 : 1;
      s['lastWin'] = s['day'];
    }

    await _save(s);
    return _toGame(s);
  }

  /// Uses the saved word, and calls the server only when the day changes.
  Future<Map<String, dynamic>> _state() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    final old = raw == null ? null : jsonDecode(raw) as Map<String, dynamic>;
    if (old != null && old['day'] == _today()) return old;

    final res = Map<String, dynamic>.from(
      await _client.rpc('get_daily_word') as Map,
    );
    if (old != null && old['day'] == res['day']) return old;

    final fresh = <String, dynamic>{
      'day': res['day'],
      'word': res['word'],
      'guesses': <String>[],
      'streak': old?['streak'] ?? 0,
      'lastWin': old?['lastWin'],
    };
    await _save(fresh);
    return fresh;
  }

  Future<void> _save(Map<String, dynamic> s) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(s));
  }

  WordGame _toGame(Map<String, dynamic> s) {
    final answer = s['word'] as String;
    final words = List<String>.from(s['guesses'] as List);
    final status = words.contains(answer)
        ? 'won'
        : words.length >= 6
            ? 'lost'
            : 'playing';

    final last = s['lastWin'] as String?;
    final alive = last != null &&
        DateTime.parse(s['day']).difference(DateTime.parse(last)).inDays <= 1;

    return WordGame(
      day: s['day'] as String,
      status: status,
      streak: alive ? s['streak'] as int : 0,
      answer: status == 'playing' ? null : answer,
      guesses: [for (final w in words) WordGuess(w, _marks(w, answer))],
    );
  }

  /// Green first, then yellow, so repeated letters aren't counted twice.
  String _marks(String guess, String answer) {
    final marks = List.filled(5, 'x');
    final rest = <String>[];
    for (var i = 0; i < 5; i++) {
      if (guess[i] == answer[i]) {
        marks[i] = 'g';
      } else {
        rest.add(answer[i]);
      }
    }
    for (var i = 0; i < 5; i++) {
      if (marks[i] != 'g' && rest.remove(guess[i])) marks[i] = 'y';
    }
    return marks.join();
  }
}
