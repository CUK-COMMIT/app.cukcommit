import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cuk_commit/core/utils/network_safe.dart';
import '../models/notification_model.dart';
import 'package:cuk_commit/features/chat/models/chat_room.dart';
import 'package:cuk_commit/features/matching/models/match_result.dart';

class NotificationRepository {
  final _client = Supabase.instance.client;

  Future<List<NotificationModel>> getNotifications() async {
    final user = _client.auth.currentUser;
    if (user == null) return [];

    final res =
        await safeApi(
          () async => await _client
              .from('notifications')
              .select()
              .eq('user_id', user.id)
              .order('created_at', ascending: false),
        ) ??
        [];

    final items = res
        .map<NotificationModel>((e) => NotificationModel.fromMap(e))
        .toList();

    // Defensive filter: hide message notifications whose linked message was
    // deleted for everyone, deleted for this user, or removed.
    final linkedMessageIds = items
        .where((n) => n.type == NotificationType.message && n.messageId != null)
        .map((n) => n.messageId!)
        .toSet()
        .toList();

    if (linkedMessageIds.isNotEmpty) {
      final visibleMsgs = await safeApi(
        () async => await _client
            .from('messages')
            .select('id')
            .inFilter('id', linkedMessageIds)
            .eq('deleted_for_everyone', false)
            .not('deleted_for', 'cs', '{${user.id}}'),
      );

      if (visibleMsgs != null) {
        final visibleIds =
            visibleMsgs.map((m) => m['id'] as String).toSet();
        items.removeWhere(
          (n) =>
              n.type == NotificationType.message &&
              n.messageId != null &&
              !visibleIds.contains(n.messageId),
        );
      }
    }

    return items;
  }

  Future<void> markNotificationAsRead(String id) async {
    //print("Marking as read (in notification Repository): $id");
    final res = await safeApi(
      () async => await _client
          .from('notifications')
          .update({'is_read': true})
          .eq('id', id),
    );
    if (res == null) {
      //print("Failed to mark as read (in notification Repository): $id");
      return;
    }
    //print("Marked as read (in notification Repository): $id");
  }

  Future<void> markAllNotificationsAsRead() async {
    final user = _client.auth.currentUser!;
    final res = await safeApi(
      () async => await _client
          .from('notifications')
          .update({'is_read': true})
          .eq('user_id', user.id),
    );
    if (res == null) {
      //print("Failed to mark all as read (in notification Repository)");
      return;
    }
    //print("Marked all as read (in notification Repository)");
  }

  Future<void> deleteNotification(String id) async {
    final res = await safeApi(
      () async => await _client.from('notifications').delete().eq('id', id),
    );
    if (res == null) {
      if (kDebugMode) debugPrint("Failed to delete notification (in notification Repository): $id");
      return;
    }
    if (kDebugMode) debugPrint("Deleted notification (in notification Repository): $id");
  }

  Future<void> deleteAllNotifications() async {
    final user = _client.auth.currentUser!;
    final res = await safeApi(
      () async =>
          await _client.from('notifications').delete().eq('user_id', user.id),
    );
    if (res == null) {
      if (kDebugMode) debugPrint("Failed to delete all notifications (in notification Repository)");
      return;
    }
    if (kDebugMode) debugPrint("Deleted all notifications (in notification Repository)");
  }

  Future<MatchResult?> getMatchByUserId(String id) async {
    final res = await safeApi(
      () async => await _client
          .from('profiles')
          .select('*, profile_photos(url), profile_interests(interest)')
          .eq('id', id)
          .maybeSingle(),
    );

    if (res == null) return null;
    return MatchResult.fromSupabase(res);
  }

  Future<ChatRoom?> getChatRoomById(String roomId) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return null;

    final res = await safeApi(
      () async => await _client
          .from('chat_rooms')
          .select('''
            id,
            user_a,
            user_b,
            last_message_at,
            user_a_profile:profiles!chat_rooms_user_a_fkey (
              id,
              name,
              is_online,
              last_seen_at,
              profile_photos ( url, is_primary )
            ),
            user_b_profile:profiles!chat_rooms_user_b_fkey (
              id,
              name,
              is_online,
              last_seen_at,
              profile_photos ( url, is_primary )
            )
          ''')
          .eq('id', roomId)
          .maybeSingle(),
    );

    if (res == null) return null;

    final isUserA = res['user_a'] == userId;
    final matchProfile =
        isUserA ? res['user_b_profile'] : res['user_a_profile'];
    if (matchProfile == null) return ChatRoom.fromMap(res);

    final photos = matchProfile['profile_photos'] as List?;
    final primaryPhoto = photos?.firstWhere(
      (p) => p['is_primary'] == true,
      orElse: () => photos.isNotEmpty ? photos.first : null,
    );

    String imageUrl = (primaryPhoto?['url'] ?? '').toString();
    if (imageUrl.isNotEmpty && !imageUrl.startsWith('http')) {
      imageUrl = _client.storage.from('user_photo').getPublicUrl(imageUrl);
    }

    bool isOnline = false;
    if (matchProfile['last_seen_at'] != null) {
      final lastSeen = DateTime.parse(matchProfile['last_seen_at']).toLocal();
      isOnline = DateTime.now().difference(lastSeen).inMinutes.abs() < 5;
    }

    return ChatRoom(
      id: res['id'],
      userId: userId,
      matchId: matchProfile['id'],
      matchName: matchProfile['name'] ?? 'Match',
      matchImage: imageUrl,
      isMatchOnline: isOnline,
      createdAt: res['last_message_at'] != null
          ? DateTime.parse(res['last_message_at']).toLocal()
          : DateTime.now(),
    );
  }

  /// Save FCM token to user's profile for push notifications
  Future<void> setFcmToken(String token) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      // //print('⚠️ Cannot set FCM token: User not logged in');
      return;
    }

    await safeApi(() async {
      await _client
          .from('profiles')
          .update({
            'fcm_token': token,
            'fcm_token_updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', user.id);

      // //print('✅ FCM token saved for user: ${user.id}');
    });
  }
}
