import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/icebreaker.dart';
import 'package:cuk_commit/core/utils/network_safe.dart';

class IcebreakerRepository {
  final _supabase = Supabase.instance.client;

  // ================= ICEBREAKERS =================
  Future<List<Icebreaker>> getIcebreakers() async {
    final res = await safeApi(
      () => _supabase.from('icebreakers').select().order('difficulty'),
    );

    if (res == null) return [];

    return (res as List).map((e) => Icebreaker.fromMap(e)).toList();
  }

  // ================= USER ANSWERS =================
  Future<Map<String, List<IcebreakerAnswer>>> getUserAnswers({
    String? userId,
  }) async {
    final uid = userId ?? _supabase.auth.currentUser!.id;

    final res = await safeApi(
      () => _supabase.from('icebreaker_answers').select().eq('user_id', uid),
    );

    if (res == null) return {};

    final Map<String, List<IcebreakerAnswer>> grouped = {};

    for (final row in res) {
      final ans = IcebreakerAnswer.fromMap(row);
      grouped.putIfAbsent(ans.icebreakerId, () => []).add(ans);
    }

    return grouped;
  }

  // ================= SAVE ANSWER =================
  Future<void> saveAnswers(
    String icebreakerId,
    String answer, {
    String? userId,
    bool isPublic = true,
  }) async {
    final uid = userId ?? _supabase.auth.currentUser!.id;

    await safeApi(
      () => _supabase.from('icebreaker_answers').insert({
        'icebreaker_id': icebreakerId,
        'user_id': uid,
        'answer': answer,
        'is_public': isPublic,
      }),
    );
  }

  // ================= MATCH ANSWERS =================
  Future<List<IcebreakerAnswer>> getMatchAnswers(String matchId) async {
    final res = await safeApi(
      () => _supabase
          .from('icebreaker_answers')
          .select()
          .eq('user_id', matchId)
          .eq('is_public', true),
    );

    if (res == null) return [];

    return (res as List).map((e) => IcebreakerAnswer.fromMap(e)).toList();
  }

  // ================= SMART SUGGESTION =================
  Future<Icebreaker?> getSuggestedIcebreaker(String matchId) async {
    final uid = _supabase.auth.currentUser!.id;

    final res = await safeApi(
      () => _supabase.rpc(
        'get_random_icebreaker',
        params: {'uid': uid, 'mid': matchId},
      ),
    );

    if (res == null || res.isEmpty) return null;

    return Icebreaker.fromMap(res.first);
  }
}
