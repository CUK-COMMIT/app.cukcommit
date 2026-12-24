import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cuk_commit/core/utils/network_safe.dart';
import '../models/notification_model.dart';
import 'package:cuk_commit/features/chat/models/chat_room.dart';
import 'package:cuk_commit/features/matching/models/match_result.dart';

class NotificationRepository {
  final _client = Supabase.instance.client;

  Future<List<NotificationModel>> getNotifications() async {
    final user = _client.auth.currentUser!;
    final res =
        await safeApi(
          () async => await _client
              .from('notifications')
              .select()
              .eq('user_id', user.id)
              .order('created_at', ascending: false),
        ) ??
        [];

    return res
        .map<NotificationModel>((e) => NotificationModel.fromMap(e))
        .toList();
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
    final res = await safeApi(
      () async => await _client
          .from('chat_rooms')
          .select()
          .eq('id', roomId)
          .maybeSingle(),
    );

    if (res == null) return null;
    return ChatRoom.fromMap(res);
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
