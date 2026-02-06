import 'dart:convert';

import 'package:cuk_commit/features/matching/models/badge.dart';
import 'package:cuk_commit/core/utils/network_safe.dart';
// import 'package:flutter/cupertino.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/exclusive_content.dart';
import '../models/match_criteria.dart';
import '../models/match_result.dart';

class MatchingRepository {
  final SupabaseClient _client = Supabase.instance.client;

  // CACHE
  static const _matchCacheKey = "cached_matches";
  static const _matchTimeKey = "cached_matches_time";

  // ---- PREMIUM FLAG ----
  bool _isPremium = false;

  bool isPremiumUser() => _isPremium;

  void setPremiumStatus(bool isPremium) {
    _isPremium = isPremium;
  }

  // MATCHES

  static const String _profileSelectQuery = '''
      id,
      roll_no,
      name,
      bio,
      department,
      year,
      gender,
      is_online,
      is_active,
      verification_status,
      created_at,
      profile_photos!profile_photos_user_id_fkey(
        url,
        is_primary,
        slot_index
      ),
      profile_interests!profile_interests_user_id_fkey(
        interest
      ) 
    ''';

  Future<List<MatchResult>> getMatchesFromEngine() async {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception("Not logged in");

    print('user.id (in match repo): ${user.id}');

    final res = await safeApi(
      () => _client.functions.invoke(
        'getMatches',
        body: {
          'user_id': user.id,
          'limit': 20,
          'offset': 0,
        },
      ),
    );

    // print(res?.data?.toString());

    if (res == null || res.status != 200) {
      throw Exception(res?.data ?? "Match engine failed");
    }

    final body = res.data as List<dynamic>;

    if (body.isEmpty) {
      throw Exception("Engine error");
    }

    final List data = body;

    if (data.isEmpty) return [];

    // final ids = data.map((e) => e['id'] as String).toList();
    // print(ids);

    // final matchedUsers = await safeApi(
    //   () => _client
    //       .from('matches')
    //       .select('user_a,user_b')
    //       .or('user_a.eq.${user.id},user_b.eq.${user.id}'),
    // );

    // final blockedUsers = await safeApi(
    //   () => _client
    //       .from("blocks")
    //       .select("user_id,blocked_user_id")
    //       .or("user_id.eq.${user.id},blocked_user_id.eq.${user.id}"),
    // );

    // final blockedIds = (blockedUsers as List)
    //     .map((e) {
    //       if (e['user_id'] == user.id) return e['blocked_user_id'];
    //       return e['user_id'];
    //     })
    //     .whereType<String>()
    //     .toList();

    // // print("UserId: ${user.id}");

    // // print("matchedUsers: ${matchedUsers.toString()}");
    // // print("blockedUsers: ${blockedUsers.toString()}");

    // final matchedIds = (matchedUsers as List)
    //     .map((e) => e['user_a'] == user.id ? e['user_b'] : e['user_a'])
    //     .toList();
    // // print("matchedIds: ${matchedIds.toString()}");
    // print("blockedIds: ${blockedIds.toString()}");

    // final profiles = await safeApi(
    //   () => _client
    //       .from('profiles')
    //       .select(_profileSelectQuery)
    //       .inFilter('id', ids) // engine result
    // .not(
    //   'id',
    //   'in',
    //   matchedIds.isEmpty
    //       ? ['00000000-0000-0000-0000-000000000000']
    //       : matchedIds,
    // )
    // .not(
    //   'id',
    //   'in',
    //   blockedIds.isEmpty
    //       ? ['00000000-0000-0000-0000-000000000000']
    //       : blockedIds,
    // ),
    // );

    // if (profiles == null) return [];

    // print("profiles: $profiles");

    // Update last seen unless true premium + incognito enabled
    // final incognito = criteria.isIncognitoMode;
    // if (!incognito || !isPremiumUser()) {
    //   await _updateLastActive();
    // }

    if (!isPremiumUser()) await _updateLastActive();

    print("Matches: $data");

    // debugPrint(profiles.toString());

    final results = data.map((e) => MatchResult.fromSupabase(e)).toList();

    // Cache using model serialization
    await cacheMatches(results.map((e) => e.toJson()).toList());

    return results;
  }

  Future<List<MatchResult>> getMyMatches() async {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception("Not logged in");

    final res = await safeApi(
      () => _client
          .from('matches')
          .select('user_a,user_b,is_messaged')
          .or('user_a.eq.${user.id},user_b.eq.${user.id}')
          .eq('is_messaged', false),
    );

    final blockedUsers = await safeApi(
      () => _client
          .from("blocks")
          .select("blocked_user_id")
          .eq("user_id", user.id),
    );

    if (res == null) return [];

    final rows = (res as List).cast<Map<String, dynamic>>();
    if (rows.isEmpty) return [];

    final blockedIds = (blockedUsers as List)
        .map((e) => e['blocked_user_id'] as String)
        .toList();
    if (blockedIds.isEmpty) return [];

    final otherIds = rows.map((m) {
      return m['user_a'] == user.id ? m['user_b'] : m['user_a'];
    }).toList();

    final profiles = await safeApi(
      () => _client
          .from('profiles')
          .select('''
          id,
          roll_no,
          name,
          bio,
          department,
          year,
          gender,
          is_online,
          last_seen_at,
          profile_photos(url,is_primary,slot_index),
          profile_interests(interest)
        ''')
          .inFilter('id', otherIds)
          .neq('id', blockedIds),
    );

    if (profiles == null) return [];

    return (profiles as List).map((e) => MatchResult.fromSupabase(e)).toList();
  }

  Future<void> cacheMatches(List<Map<String, dynamic>> matches) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_matchCacheKey, jsonEncode(matches));
    await prefs.setInt(_matchTimeKey, DateTime.now().millisecondsSinceEpoch);
  }

  Future<List<Map<String, dynamic>>> getCachedMatches() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_matchCacheKey);
    if (raw == null) return [];
    return (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
  }

  Future<void> _updateLastActive() async {
    final user = _client.auth.currentUser;
    if (user == null) return;

    await safeApi(
      () => _client
          .from('profiles')
          .update({
            'last_seen_at': DateTime.now().toIso8601String(),
            'is_online': true,
          })
          .eq('id', user.id),
    );
  }

  Future<MatchResult?> getMatchById(String matchProfileId) async {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception("Not logged in");

    final res = await safeApi(
      () => _client
          .from('profiles')
          .select(_profileSelectQuery)
          .eq('id', matchProfileId)
          .maybeSingle(),
    );

    if (res == null) return null;

    return MatchResult.fromSupabase(res);
  }

  List<Badge> getPremiumBadges() {
    return Badge.allBadges;
  }

  // ============================================================
  // MATCH CRITERIA CACHE
  // ============================================================

  Future<void> saveMatchCriteria(MatchCriteria criteria) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('match_criteria', jsonEncode(criteria.toMap()));
  }

  Future<MatchCriteria> getMatchCriteria() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString('match_criteria');
    if (jsonStr == null) return const MatchCriteria();

    try {
      return MatchCriteria.fromMap(jsonDecode(jsonStr));
    } catch (_) {
      return const MatchCriteria();
    }
  }

  // ============================================================
  // ACTIONS
  //
  // IMPORTANT:
  // We must store the TARGET id (auth uuid),
  // not profiles.id (row uuid)
  // ============================================================

  Future<void> removeMatch(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_matchCacheKey);
    if (raw == null) return;

    final list = (jsonDecode(raw) as List).where((m) => m['id'] != id).toList();

    await prefs.setString(_matchCacheKey, jsonEncode(list));
  }

  Future<void> likeProfile({
    required String targetUserId,
    String? targetProfileId,
  }) async {
    final user = _client.auth.currentUser!;

    await safeApi(
      () => _client.rpc(
        'increment_like',
        params: {'p_user': user.id, 'p_target': targetUserId},
      ),
    );

    await removeMatch(targetUserId);
  }

  Future<void> dislikeProfile({
    required String targetUserId,
    String? targetProfileId,
  }) async {
    final user = _client.auth.currentUser!;

    await safeApi(
      () => _client.rpc(
        'increment_dislike',
        params: {'p_user': user.id, 'p_target': targetUserId},
      ),
    );

    await removeMatch(targetUserId);
  }

  Future<void> superLikeProfile({
    required String targetUserId,
    String? targetProfileId,
  }) async {
    final user = _client.auth.currentUser!;

    await safeApi(
      () => _client.rpc(
        'increment_superlike',
        params: {'p_user': user.id, 'p_target': targetUserId},
      ),
    );

    await removeMatch(targetUserId);
  }

  Future<void> reportProfile({
    required String targetUserId,
    required String reason,
    String? targetProfileId,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception("Not logged in");

    await safeApi(
      () => _client.from("reports").insert({
        "user_id": user.id,
        "reported_user_id": targetUserId,
        "reason": reason,
        if (targetProfileId != null) "reported_profile_id": targetProfileId,
      }),
    );
  }

  // ============================================================
  // EXCLUSIVE CONTENT
  //
  // Tries Supabase first, falls back to mock list
  // ============================================================

  final List<ExclusiveContent> _mockExclusiveContent = [
    ExclusiveContent(
      id: "1",
      title: "Exclusive Content 1",
      description: "This is exclusive content 1",
      imageUrl: "https://via.placeholder.com/150",
      content: "This is the content of exclusive content 1",
      publishDate: DateTime.now(),
      tags: ["tag1", "tag2"],
      requiredMonths: 3,
    ),
  ];

  Future<List<ExclusiveContent>> getExclusiveContent() async {
    try {
      final res = await safeApi(
        () => _client
            .from('exclusive_content')
            .select(
              'id,title,description,image_url,content,publish_date,tags,required_months',
            )
            .order('publish_date', ascending: false),
      );

      if (res == null) return _mockExclusiveContent;

      final list = (res as List).cast<Map<String, dynamic>>();

      return list
          .map(
            (e) => ExclusiveContent(
              id: e['id'].toString(),
              title: (e['title'] ?? '') as String,
              description: (e['description'] ?? '') as String,
              imageUrl: (e['image_url'] ?? '') as String,
              content: (e['content'] ?? '') as String,
              publishDate:
                  DateTime.tryParse((e['publish_date'] ?? '').toString()) ??
                  DateTime.now(),
              tags: ((e['tags'] ?? []) as List)
                  .map((x) => x.toString())
                  .toList(),
              requiredMonths: (e['required_months'] ?? 0) as int,
            ),
          )
          .toList();
    } catch (_) {
      // fallback
      await Future.delayed(const Duration(milliseconds: 200));
      return _mockExclusiveContent;
    }
  }
}
