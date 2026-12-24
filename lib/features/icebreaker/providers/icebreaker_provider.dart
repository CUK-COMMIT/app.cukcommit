import 'package:cuk_commit/core/utils/network_safe.dart';
import '../repositories/icebreaker_repository.dart';
import 'package:flutter/material.dart';
import '../models/icebreaker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class IcebreakerProvider with ChangeNotifier {
  List<Icebreaker> _icebreakers = [];
  Map<String, List<IcebreakerAnswer>> _userAnswers = {};
  Map<String, List<IcebreakerAnswer>> _matchAnswers = {};
  bool _isLoading = false;
  String? _error;
  final _supabase = Supabase.instance.client;

  IcebreakerProvider({required IcebreakerRepository repository}) {
    _loadIcebreakers();
  }

  List<Icebreaker> get icebreakers => _icebreakers;
  Map<String, List<IcebreakerAnswer>> get userAnswers => _userAnswers;
  Map<String, List<IcebreakerAnswer>> get matchAnswers => _matchAnswers;
  bool get isLoading => _isLoading;
  String? get error => _error;

  /* ================= LOAD ================= */

  Future<void> _loadIcebreakers() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final uid = _supabase.auth.currentUser!.id;

      final iceRes =
          await safeApi(
            () async => await _supabase
                .from('icebreakers')
                .select()
                .order('created_at'),
          ) ??
          [];

      _icebreakers = iceRes
          .map<Icebreaker>((e) => Icebreaker.fromMap(e))
          .toList();

      final ansRes =
          await safeApi(
            () async => await _supabase
                .from('icebreaker_answers')
                .select()
                .eq('user_id', uid),
          ) ??
          [];

      final grouped = <String, List<IcebreakerAnswer>>{};
      for (final a in ansRes) {
        final ans = IcebreakerAnswer.fromMap(a);
        grouped.putIfAbsent(ans.icebreakerId, () => []);
        grouped[ans.icebreakerId]!.add(ans);
      }

      _userAnswers = grouped;
    } catch (e) {
      _error = e.toString();
      // print("IcebreakerProvider: _loadIcebreakers error: $_error");
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /* ================= SAVE ANSWER ================= */

  Future<void> saveAnswer(
    String icebreakerId,
    String answer, {
    bool isPublic = true,
  }) async {
    try {
      final uid = _supabase.auth.currentUser!.id;

      // print('Icebreaker ID (Icebreaker Provider): $icebreakerId');
      // print('Answer (Icebreaker Provider): $answer');
      // print('Is Public (Icebreaker Provider): $isPublic');
      // print('User ID (Icebreaker Provider): $uid');

      await safeApi(
        () async => await _supabase.from('icebreaker_answers').upsert({
          'icebreaker_id': icebreakerId,
          'user_id': uid,
          'answer': answer,
          'is_public': isPublic,
        }),
      );

      // print('Response (Icebreaker Provider): $res');

      // Always reload DB (source of truth)
      await _loadIcebreakers();
    } catch (e) {
      _error = e.toString();
      // print("IcebreakerProvider: saveAnswer error: $_error");
      notifyListeners();
    }
  }

  Future<void> updateAnswer(
    String icebreakerId,
    String answer, {
    bool isPublic = true,
  }) async {
    try {
      final uid = _supabase.auth.currentUser!.id;

      // print('Icebreaker ID (Icebreaker Provider): $icebreakerId');
      // print('Answer (Icebreaker Provider): $answer');
      // print('Is Public (Icebreaker Provider): $isPublic');
      // print('User ID (Icebreaker Provider): $uid');

      await safeApi(
        () async => await _supabase
            .from('icebreaker_answers')
            .update({'answer': answer, 'is_public': isPublic})
            .eq('icebreaker_id', icebreakerId)
            .eq('user_id', uid),
      );

      // print('Response (Icebreaker Provider): $res');

      // Always reload DB (source of truth)
      await _loadIcebreakers();
    } catch (e) {
      // _error = e.toString();
      // print("IcebreakerProvider: saveAnswer error: $_error");
      notifyListeners();
    }
  }

  /* ================= FILTER HELPERS ================= */

  List<Icebreaker> getUnansweredIcebreakers() {
    return _icebreakers
        .where(
          (icebreaker) =>
              !_userAnswers.containsKey(icebreaker.id) ||
              _userAnswers[icebreaker.id]!.isEmpty,
        )
        .toList();
  }

  List<Icebreaker> getAnsweredIcebreakers() {
    return _icebreakers
        .where(
          (icebreaker) =>
              _userAnswers.containsKey(icebreaker.id) &&
              _userAnswers[icebreaker.id]!.isNotEmpty,
        )
        .toList();
  }

  /* ================= MATCH ANSWERS ================= */

  Future<void> loadMatchAnswers(String matchId) async {
    _matchAnswers = {};
    notifyListeners();
    try {
      final res =
          await safeApi(
            () async => await _supabase
                .from('icebreaker_answers')
                .select()
                .eq('user_id', matchId)
                .eq('is_public', true),
          ) ??
          [];

      final grouped = <String, List<IcebreakerAnswer>>{};
      for (final a in res) {
        final ans = IcebreakerAnswer.fromMap(a);
        grouped.putIfAbsent(ans.icebreakerId, () => []);
        grouped[ans.icebreakerId]!.add(ans);
      }

      _matchAnswers = grouped;
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    }
  }

  List<IcebreakerAnswer> getMatchAnswersForIcebreaker(String icebreakerId) {
    return _matchAnswers[icebreakerId] ?? [];
  }

  /* ================= SUGGESTED ================= */

  Future<Icebreaker?> getSuggestedIcebreaker(String matchId) async {
    try {
      final uid = _supabase.auth.currentUser!.id;

      final res = await safeApi(
        () async => await _supabase.rpc(
          'get_random_icebreaker',
          params: {'uid': uid, 'mid': matchId},
        ),
      );

      if (res == null || res.isEmpty) return null;

      return Icebreaker.fromMap(res.first);
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return null;
    }
  }

  /* ================= UTIL ================= */

  void clearError() {
    _error = null;
    notifyListeners();
  }
}
