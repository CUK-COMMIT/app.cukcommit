import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:cuk_commit/core/enums/message_type.dart';
import 'package:cuk_commit/core/services/supabase_storage_service.dart';
import 'package:cuk_commit/core/utils/network_safe.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/chat_message.dart';
import '../models/chat_room.dart';

class ChatRepository {
  final SupabaseClient _client = Supabase.instance.client;
  static const String _messagesCacheKey = 'chat_messages_cache';

  // ================= CHAT ROOMS =================

  Future<List<ChatRoom>> getChatRooms(String userId) async {
    final res = await safeApi(
      () => Supabase.instance.client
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
            ),
            messages (
              id,
              content,
              media_url,
              message_type,
              created_at,
              sender_id,
              is_read,
              deleted_for,
              deleted_for_everyone
            )
          ''')
          .or('user_a.eq.$userId,user_b.eq.$userId')
          .not('deleted_for', 'cs', '{$userId}')
          .order('last_message_at', ascending: false)
          .order('created_at', ascending: false, referencedTable: 'messages'),
    );

    if (res == null) throw Exception('Network');

    final rooms = (res as List)
        .map((room) {
          final isUserA = room['user_a'] == userId;
          final matchProfile = isUserA
              ? room['user_b_profile']
              : room['user_a_profile'];

          if (matchProfile == null) return null;

          final photos = matchProfile['profile_photos'] as List?;
          final primaryPhoto = photos?.firstWhere(
            (p) => p['is_primary'] == true,
            orElse: () => photos.isNotEmpty ? photos.first : null,
          );

          String imageUrl = primaryPhoto?['url'] ?? '';
          // Convert storage path to public URL if needed
          if (imageUrl.isNotEmpty && !imageUrl.startsWith('http')) {
            imageUrl = SupabaseStorageService.publicUrl(imageUrl);
          }

          // Filter out messages deleted for this user or for everyone
          var messages = (room['messages'] as List?)?.where((m) {
            if (m['deleted_for_everyone'] == true) return false;
            final deletedFor = m['deleted_for'];
            if (deletedFor is List && deletedFor.contains(userId)) return false;
            if (deletedFor is String && deletedFor.contains(userId)) return false;
            return true;
          }).toList();
          if (messages != null) {
            messages.sort(
              (a, b) => DateTime.parse(
                a['created_at'],
              ).compareTo(DateTime.parse(b['created_at'])),
            );
          }
          final lastMsg = (messages != null && messages.isNotEmpty)
              ? messages.last
              : null;

          // Check if user is online (within last 5 minutes)
          bool isOnline = false;
          if (matchProfile['last_seen_at'] != null) {
            final lastSeen = DateTime.parse(
              matchProfile['last_seen_at'],
            ).toLocal();
            final diff = DateTime.now().difference(lastSeen);
            isOnline = diff.inMinutes.abs() < 5;
          }

          final roomUpdatedAt =
              DateTime.parse(room['last_message_at']).toLocal();
          final lastMsgTime = lastMsg != null
              ? DateTime.parse(lastMsg['created_at']).toLocal()
              : null;

          return ChatRoom(
            id: room['id'],
            userId: userId,
            matchId: matchProfile['id'],
            matchName: matchProfile['name'] ?? 'Match',
            matchImage: imageUrl,
            isMatchOnline: isOnline,
            createdAt: roomUpdatedAt,
            lastActivity: lastMsgTime ?? roomUpdatedAt,
            lastMessage: lastMsg == null
                ? null
                : ChatMessage(
                    id: (lastMsg['id'] ?? '').toString(),
                    content: (lastMsg['content'] ?? '').toString(),
                    mediaUrl: lastMsg['media_url'],
                    messageType: _parseType(lastMsg['message_type']),
                    timestamp: lastMsgTime!,
                    senderId: lastMsg['sender_id'],
                    receiverId: '',
                    isRead: lastMsg['is_read'] ?? false,
                  ),
            unreadCount: (messages != null)
                ? messages
                      .where(
                        (m) => m['sender_id'] != userId && m['is_read'] != true,
                      )
                      .length
                : 0,
          );
        })
        .whereType<ChatRoom>()
        .toList();

    // Always sort most-recent non-deleted message first (WhatsApp/Instagram style)
    rooms.sort((a, b) {
      final tA = a.lastActivity ?? a.createdAt;
      final tB = b.lastActivity ?? b.createdAt;
      return tB.compareTo(tA);
    });

    return rooms;
  }
  // ================= MESSAGES =================

  // ================= MESSAGE CACHE (OFFLINE LOAD) =================

  Future<void> cacheMessages(String roomId, List<ChatMessage> messages) async {
    final prefs = await SharedPreferences.getInstance();
    final cache = prefs.getString(_messagesCacheKey);
    Map<String, dynamic> data = cache != null ? jsonDecode(cache) : {};

    data[roomId] = messages.map((m) => m.toMap()).toList();
    await prefs.setString(_messagesCacheKey, jsonEncode(data));
  }

  Future<List<ChatMessage>> getCachedMessages(String roomId) async {
    final prefs = await SharedPreferences.getInstance();
    final cache = prefs.getString(_messagesCacheKey);
    if (cache == null) return [];

    final data = jsonDecode(cache);
    if (!data.containsKey(roomId)) return [];

    return (data[roomId] as List).map((m) => ChatMessage.fromMap(m)).toList();
  }

  static const int defaultMessagePageSize = 30;

  Future<List<ChatMessage>> getChatMessages(
    String roomId, {
    int limit = defaultMessagePageSize,
    DateTime? before,
  }) async {
    final uid = _client.auth.currentUser!.id;

    final res = await safeApi(() {
      var query = _client
          .from('messages')
          .select()
          .eq('room_id', roomId)
          .eq('deleted_for_everyone', false)
          .not('deleted_for', 'cs', '{$uid}');

      if (before != null) {
        query = query.lt('created_at', before.toUtc().toIso8601String());
      }

      return query.order('created_at', ascending: false).limit(limit);
    });

    if (res == null) return [];

    final items = (res as List).map((m) {
      return ChatMessage(
        id: m['id'],
        content: m['content'] ?? '',
        mediaUrl: m['media_url'],
        messageType: _parseType(m['message_type']),
        replyToId: m['reply_to_id'],
        replyToSenderId: m['reply_to_sender_id'],
        replyToContent: m['reply_to_content'],
        senderId: m['sender_id'],
        receiverId: '',
        timestamp: DateTime.parse(m['created_at']).toLocal(),
        isRead: m['is_read'] ?? false,
      );
    }).toList();

    // Return oldest -> newest for chat ListView display
    return items.reversed.toList();
  }

  /// Fetches all non-deleted image and video messages in [roomId], newest first.
  Future<List<ChatMessage>> getRoomMedia(String roomId, String userId) async {
    final res = await safeApi(() {
      return _client
          .from('messages')
          .select('''
            id,
            content,
            media_url,
            message_type,
            created_at,
            sender_id,
            is_read,
            deleted_for,
            deleted_for_everyone
          ''')
          .eq('room_id', roomId)
          .inFilter('message_type', ['image', 'video'])
          .not('media_url', 'is', null)
          .order('created_at', ascending: false);
    });

    if (res == null) return [];

    final List<ChatMessage> items = [];
    for (final m in (res as List)) {
      if (m['deleted_for_everyone'] == true) continue;
      final deletedFor = m['deleted_for'];
      if (deletedFor is List && deletedFor.contains(userId)) continue;
      if (deletedFor is String && deletedFor.contains(userId)) continue;

      String? url = m['media_url']?.toString();
      if (url == null || url.isEmpty) continue;
      if (!url.startsWith('http')) {
        url = SupabaseStorageService.publicUrl(url);
      }

      items.add(
        ChatMessage(
          id: m['id'] ?? '',
          content: m['content'] ?? '',
          mediaUrl: url,
          messageType: _parseType(m['message_type']),
          senderId: m['sender_id'] ?? '',
          receiverId: '',
          timestamp: DateTime.parse(m['created_at']).toLocal(),
          isRead: m['is_read'] ?? false,
        ),
      );
    }

    return items;
  }

  // ================= SEND TEXT =================

  Future<void> sendMessage(ChatMessage msg, String roomId) async {

    try{
    final res = await safeApi(
      () => Supabase.instance.client.from('messages').insert({
        'room_id': roomId,
        'sender_id': msg.senderId,
        'content': msg.content,
        'media_url': msg.mediaUrl,
        'message_type': msg.messageType.name,
        'reply_to_id': msg.replyToId,
        'reply_to_sender_id': msg.replyToSenderId,
        'reply_to_content': msg.replyToContent,
      }),
    );

    final res2 = await safeApi(
      () => Supabase.instance.client
          .from('chat_rooms')
          .update({'last_message_at': DateTime.now().toUtc().toIso8601String()})
          .eq('id', roomId),
    );

    markMessagesAsRead(roomId, msg.senderId);

    if (kDebugMode) debugPrint("res: $res");
    if (kDebugMode) debugPrint("res2: $res2");
  } catch (e) {
    if (kDebugMode) debugPrint("Error: $e");
  }
  }

  // ================= READ RECEIPTS =================

  Future<void> markMessagesAsRead(String roomId, String userId) async {
    await safeApi(
      () => _client
          .from('messages')
          .update({'is_read': true})
          .eq('room_id', roomId)
          .neq('sender_id', userId),
    );
  }

  Future<void> markMatchAsMessaged(String userA, String userB) async {
    await safeApi(
      () => Supabase.instance.client
          .from('matches')
          .update({'is_messaged': true})
          .or(
            'and(user_a.eq.$userA,user_b.eq.$userB),and(user_a.eq.$userB,user_b.eq.$userA)',
          ),
    );
  }

  // ================= ROOM LOGIC =================

  Future<ChatRoom?> getChatRoomByMatchId(String userId, String matchId) async {
    final res = await safeApi(
      () => _client
          .from('chat_rooms')
          .select()
          .or(
            'and(user_a.eq.$userId,user_b.eq.$matchId),and(user_a.eq.$matchId,user_b.eq.$userId)',
          )
          .maybeSingle(),
    );

    if (res == null) return null;

    return ChatRoom(
      id: res['id'],
      userId: userId,
      matchId: matchId,
      matchName: '',
      matchImage: '',
      isMatchOnline: false,
      createdAt: DateTime.parse(res['last_message_at']).toLocal(),
      lastActivity: DateTime.parse(res['last_message_at']).toLocal(),
    );
  }

  Future<String> createRoomIfNotExists(String a, String b) async {
    final existing = await getChatRoomByMatchId(a, b);
    if (existing != null) return existing.id;

    final res = await safeApi(
      () => _client
          .from('chat_rooms')
          .insert({
            'user_a': a,
            'user_b': b,
            'last_message_at': DateTime.now().toUtc().toIso8601String(),
          })
          .select('id')
          .single(),
    );

    if (res == null) return '';
    return res['id'];
  }

  // ================= MODERATION =================

  // Future<void> blockUser(
  //   String userId,
  //   String blockedUserId,
  //   String? roomId,
  // ) async {
  //   await _client.from('blocks').insert({
  //     'user_id': userId,
  //     'blocked_user_id': blockedUserId,
  //   });

  //   print('roomId: $roomId');
  //   if (roomId != null) {
  //     await deleteAllMessages(roomId);
  //     await deleteRoom(roomId);
  //   }
  // }

  Future<void> blockUser(String blockedUserId, String roomId) async {
    await safeApi(
      () => _client.rpc(
        'block_user_and_cleanup',
        params: {'target_user': blockedUserId, 'rid': roomId},
      ),
    );
  }

  /// Delete an entire conversation only for the current user (WhatsApp-style).
  /// Hides the room and marks existing messages deleted_for current user.
  Future<void> deleteConversationForMe(String roomId) async {
    await safeApi(
      () => _client.rpc(
        'delete_conversation_for_user',
        params: {'rid': roomId},
      ),
    );
  }

  /// Delete message only for me
  Future<void> deleteMessagesForMe(List<String> messageIds) async {
    final uid = _client.auth.currentUser!.id;
    // print(
    //   'Repo: deleteMessagesForMe called for ids: $messageIds for user: $uid',
    // );

    try {
      await safeApi(
        () => _client.rpc(
          'append_deleted_for',
          params: {'message_ids': messageIds, 'uid': uid},
        ),
      );
    } catch (e) {
      // print('Repo: Error in deleteMessagesForMe RPC: $e');
      rethrow;
    }
  }

  /// Unsend (delete for everyone) — only own messages
  Future<void> unsendMessages(List<String> messageIds) async {
    final uid = _client.auth.currentUser!.id;
    // print('Repo: unsendMessages called for ids: $messageIds for user: $uid');

    await safeApi(
      () => _client
          .from('messages')
          .update({'deleted_for_everyone': true})
          .inFilter('id', messageIds)
          .eq('sender_id', uid)
          .select(),
    );
  }

  // Future<void> deleteRoom(String roomId) async {
  //   await _client.from('messages').delete().eq('room_id', roomId);
  //   await _client.from('chat_rooms').delete().eq('id', roomId);
  // }

  // Future<void> reportUser(
  //   String userId,
  //   String reportedUserId,
  //   String reason,
  // ) async {
  //   await _client.from('reports').insert({
  //     'reporter_id': userId,
  //     'reported_user_id': reportedUserId,
  //     'reason': reason,
  //   });
  // }

  Future<void> reportUser(
    String reportedUserId,
    String reason,
    String roomId,
  ) async {
    await safeApi(
      () => _client.from('reports').insert({
        'reported_user_id': reportedUserId,
        'reason': reason,
      }),
    );

    await safeApi(
      () => _client.rpc(
        'block_user_and_cleanup',
        params: {'target_user': reportedUserId, 'rid': roomId},
      ),
    );
  }

  // ================= HELPERS =================

  MessageType _parseType(String? t) {
    switch (t) {
      case 'image':
        return MessageType.image;
      case 'video':
        return MessageType.video;
      // case 'audio':
      //   return MessageType.audio;
      default:
        return MessageType.text;
    }
  }

  // ================= PENDING / OFFLINE MESSAGES =================
  static const String _pendingMessagesKey = 'pending_messages_queue';

  Future<void> savePendingMessage(ChatMessage msg, String roomId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final List<String> list = prefs.getStringList(_pendingMessagesKey) ?? [];

      final Map<String, dynamic> data = {
        'roomId': roomId,
        'message': msg.toMap(),
      };

      list.add(jsonEncode(data));
      await prefs.setStringList(_pendingMessagesKey, list);
    } catch (e) {
      // print('Error saving pending message: $e');
    }
  }

  Future<List<Map<String, dynamic>>> getPendingMessages() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final List<String> list = prefs.getStringList(_pendingMessagesKey) ?? [];

      return list.map((e) => jsonDecode(e) as Map<String, dynamic>).toList();
    } catch (e) {
      return [];
    }
  }

  Future<void> removePendingMessage(String msgId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final List<String> list = prefs.getStringList(_pendingMessagesKey) ?? [];

      list.removeWhere((e) {
        try {
          final map = jsonDecode(e);
          final msgMap = map['message'];
          return msgMap['id'] == msgId;
        } catch (_) {
          return false;
        }
      });

      await prefs.setStringList(_pendingMessagesKey, list);
    } catch (e) {}
  }

  // ================= PENDING DELETES =================
  static const String _pendingDeletesKey = 'pending_delete_queue';

  Future<void> savePendingDelete(List<String> ids, bool unsend) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_pendingDeletesKey) ?? [];

      list.add(jsonEncode({'ids': ids, 'unsend': unsend}));

      await prefs.setStringList(_pendingDeletesKey, list);
    } catch (e) {
      // print('Error saving pending delete: $e');
    }
  }

  Future<List<Map<String, dynamic>>> getPendingDeletes() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_pendingDeletesKey) ?? [];
      return list.map((e) => jsonDecode(e) as Map<String, dynamic>).toList();
    } catch (e) {
      return [];
    }
  }

  Future<void> removePendingDelete(Map<String, dynamic> item) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_pendingDeletesKey) ?? [];

      final encoded = jsonEncode(item);
      list.removeWhere((e) => e == encoded);
      await prefs.setStringList(_pendingDeletesKey, list);
    } catch (e) {}
  }
}
