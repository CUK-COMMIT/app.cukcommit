import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cuk_commit/core/utils/network_safe.dart';
import '../models/confession.dart';

class ConfessionRepository {
  final SupabaseClient _client = Supabase.instance.client;

  String get _currentUserId => _client.auth.currentUser?.id ?? '';

  /// Fetch paginated public confessions, newest first using public_confessions view.
  Future<List<Confession>> getConfessions({int limit = 20, int offset = 0}) async {
    final res = await safeApi(
      () => _client
          .from('public_confessions')
          .select('id, user_id, content, is_anonymous, likes_count, created_at')
          .order('created_at', ascending: false)
          .range(offset, offset + limit - 1),
    );

    if (res == null) return [];
    final rows = List<Map<String, dynamic>>.from(res as List);
    return _processRows(rows);
  }

  /// Fetch paginated confessions for the current user, newest first using confessions table directly.
  Future<List<Confession>> getMyConfessions({int limit = 20, int offset = 0}) async {
    final uid = _currentUserId;
    if (uid.isEmpty) return [];

    final res = await safeApi(
      () => _client
          .from('confessions')
          .select('id, user_id, content, is_anonymous, likes_count, created_at')
          .eq('user_id', uid)
          .order('created_at', ascending: false)
          .range(offset, offset + limit - 1),
    );

    if (res == null) return [];
    final rows = List<Map<String, dynamic>>.from(res as List);
    return _processRows(rows);
  }

  Future<List<Confession>> _processRows(List<Map<String, dynamic>> rows) async {
    if (rows.isEmpty) return [];
    final uid = _currentUserId;

    // 1. Find which ones the current user has liked
    final ids = rows.map((r) => r['id'] as String).toList();
    Set<String> likedIds = {};
    if (ids.isNotEmpty && uid.isNotEmpty) {
      final liked = await safeApi(
        () => _client
            .from('confession_likes')
            .select('confession_id')
            .eq('user_id', uid)
            .inFilter('confession_id', ids),
      );
      if (liked != null) {
        likedIds = (liked as List<dynamic>)
            .map((l) => l['confession_id'] as String)
            .toSet();
      }
    }

    // 2. For non-anonymous posts fetch author name + primary photo
    //    Group the non-anon user IDs to do bulk fetches.
    final nonAnonUserIds = rows
        .where((r) => r['is_anonymous'] == false && r['user_id'] != null)
        .map((r) => r['user_id'] as String)
        .toSet()
        .toList();

    Map<String, String?> nameMap = {};
    Map<String, String?> photoMap = {};

    if (nonAnonUserIds.isNotEmpty) {
      // Fetch names from profiles
      final profiles = await safeApi(
        () => _client
            .from('profiles')
            .select('id, name')
            .inFilter('id', nonAnonUserIds),
      );
      if (profiles != null) {
        for (final p in (profiles as List)) {
          nameMap[p['id'] as String] = p['name'] as String?;
        }
      }

      // Fetch primary photos from profile_photos
      final photos = await safeApi(
        () => _client
            .from('profile_photos')
            .select('user_id, url, is_primary, slot_index')
            .inFilter('user_id', nonAnonUserIds)
            .order('slot_index'),
      );
      if (photos != null) {
        // Pick first primary photo per user, fallback to first photo
        final Map<String, List<Map<String, dynamic>>> byUser = {};
        for (final ph in (photos as List)) {
          final userId = ph['user_id'] as String;
          byUser.putIfAbsent(userId, () => []);
          byUser[userId]!.add(Map<String, dynamic>.from(ph as Map));
        }
        for (final entry in byUser.entries) {
          final list = entry.value;
          final primary = list.firstWhere(
            (p) => p['is_primary'] == true,
            orElse: () => list.first,
          );
          photoMap[entry.key] = primary['url'] as String?;
        }
      }
    }

    // 3. Assemble Confession objects
    return rows.map((row) {
      final isAnon = row['is_anonymous'] as bool? ?? true;
      final authorId = row['user_id'] as String?;
      return Confession(
        id: row['id'] as String,
        userId: authorId,
        content: row['content'] as String,
        isAnonymous: isAnon,
        authorName: isAnon || authorId == null ? null : nameMap[authorId],
        authorAvatarUrl: isAnon || authorId == null ? null : photoMap[authorId],
        likes: (row['likes_count'] as int?) ?? 0,
        likedByMe: likedIds.contains(row['id']),
        createdAt: row['created_at'] != null
            ? DateTime.parse(row['created_at'] as String)
            : DateTime.now(),
      );
    }).toList();
  }

  /// Post a new confession.
  Future<void> postConfession({
    required String content,
    required bool isAnonymous,
  }) async {
    final uid = _currentUserId;
    await safeApi(
      () => _client.from('confessions').insert({
        'user_id': uid,
        'content': content,
        'is_anonymous': isAnonymous,
        'likes_count': 0,
      }),
    );
  }

  /// Toggle like on a confession.
  Future<void> toggleLike(String confessionId, bool isCurrentlyLiked) async {
    final uid = _currentUserId;
    if (isCurrentlyLiked) {
      await safeApi(
        () => _client
            .from('confession_likes')
            .delete()
            .eq('user_id', uid)
            .eq('confession_id', confessionId),
      );
      await safeApi(
        () => _client.rpc('decrement_confession_likes', params: {
          'confession_id': confessionId,
        }),
      );
    } else {
      await safeApi(
        () => _client.from('confession_likes').upsert({
          'user_id': uid,
          'confession_id': confessionId,
        }),
      );
      await safeApi(
        () => _client.rpc('increment_confession_likes', params: {
          'confession_id': confessionId,
        }),
      );
    }
  }

  /// Delete own confession.
  Future<void> deleteConfession(String confessionId) async {
    final uid = _currentUserId;
    await safeApi(
      () => _client
          .from('confessions')
          .delete()
          .eq('id', confessionId)
          .eq('user_id', uid),
    );
  }
}
