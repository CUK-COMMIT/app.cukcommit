import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:cuk_commit/core/services/presence_service.dart';
import 'package:cuk_commit/core/utils/network_safe.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/chat_message.dart';
import '../models/chat_room.dart';
import '../repositories/chat_repository.dart';
import '../../../core/enums/message_type.dart';

class ChatProvider with ChangeNotifier {
  final ChatRepository _repository;
  final SupabaseClient _supabase = Supabase.instance.client;
  StreamSubscription? _connectivitySub;

  String get currentUserId => _supabase.auth.currentUser!.id;

  List<ChatRoom> _chatRooms = [];
  Map<String, List<ChatMessage>> _messages = {};
  final Map<String, RealtimeChannel> _channels = {};
  final Map<String, bool> _hasMoreMessages = {};
  final Map<String, bool> _isLoadingOlder = {};
  final Map<String, String?> _firstUnreadMessageId = {};
  String? _activeRoomId;

  bool hasMoreMessages(String roomId) => _hasMoreMessages[roomId] ?? true;
  bool isLoadingOlder(String roomId) => _isLoadingOlder[roomId] ?? false;
  String? firstUnreadMessageId(String roomId) => _firstUnreadMessageId[roomId];

  bool _isLoading = false;
  String? _error;
  bool _isFlushing = false;
  bool _isFlushingDeletes = false;
  bool _lastKnownOnline = true;

  bool get isOnline => _lastKnownOnline;

  ChatProvider({required ChatRepository repository})
    : _repository = repository {
    _forceUserOutOfRooms();
    _loadChatRooms();
    _listenConnection();
    // Initial flush in case we start with pending items
    _flushPendingMessages();
    _flushPendingDeletes();
  }

  void _listenConnection() {
    _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
      // result is now a List<ConnectivityResult> in newer versions
      final online = !results.contains(ConnectivityResult.none);
      _lastKnownOnline = online;

      if (!online) {
        // force all to offline locally
        for (int i = 0; i < _chatRooms.length; i++) {
          _chatRooms[i] = _chatRooms[i].copyWith(isMatchOnline: false);
        }
      } else {
        // re-sync presence when back online
        startPresence();
        // Give a tiny moment for network to stabilize
        Future.delayed(const Duration(seconds: 1), () {
          refreshChatRooms();
          if (_activeRoomId != null) {
            loadMessages(_activeRoomId!);
          }
          _flushPendingMessages();
          _flushPendingDeletes();
        });
      }
      notifyListeners();
    });
  }

  Future<void> _forceUserOutOfRooms() async {
    await safeRequest(
      () => _supabase
          .from('profiles')
          .update({'active_room_id': null})
          .eq('id', currentUserId),
    );
  }

  // ================= GETTERS =================
  List<ChatRoom> get chatRooms => _chatRooms;
  Map<String, List<ChatMessage>> get messages => _messages;
  bool get isLoading => _isLoading;
  String? get error => _error;
  int get totalUnreadCount => _chatRooms.fold(0, (sum, room) => sum + room.unreadCount);

  Set<String> selectedMessages = {};

  List<ChatMessage> getMessagesForChatRoom(String id) {
    final msgs = _messages[id] ?? [];
    msgs.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return msgs;
  }

  bool _hasGlobalSubscription = false;

  void _handleIncomingMessagePayload(Map<String, dynamic> m) {
    final roomId = m['room_id'] as String?;
    final msgId = m['id']?.toString();
    if (roomId == null || msgId == null || msgId.isEmpty) return;

    final roomIndex = _chatRooms.indexWhere((r) => r.id == roomId);
    if (roomIndex == -1) return; // Room doesn't belong to current user

    final isFromOtherUser = m['sender_id'] != currentUserId;
    final isActiveRoom = _activeRoomId == roomId;

    final msg = ChatMessage(
      id: msgId,
      senderId: m['sender_id'],
      receiverId: '',
      content: m['content'] ?? '',
      mediaUrl: m['media_url'],
      messageType: _parseType(m['message_type']),
      replyToId: m['reply_to_id'],
      replyToSenderId: m['reply_to_sender_id'],
      replyToContent: m['reply_to_content'],
      timestamp: DateTime.parse(m['created_at']).toLocal(),
      isRead: (isActiveRoom && isFromOtherUser) ? true : (m['is_read'] ?? false),
    );

    final list = _messages.putIfAbsent(roomId, () => []);

    // Strict deduplication by message ID (prevents double-counting & duplicates)
    final existingIdx = list.indexWhere((e) => e.id == msg.id);
    final isNewMessage = existingIdx == -1;

    if (existingIdx != -1) {
      list[existingIdx] = list[existingIdx].copyWith(
        isRead: msg.isRead || list[existingIdx].isRead,
      );
    } else {
      // Remove any optimistic local copy of the same message
      list.removeWhere(
        (e) =>
            e.id.startsWith('local-') &&
            e.content == msg.content &&
            e.senderId == msg.senderId,
      );
      list.add(msg);
    }

    if (isActiveRoom && isFromOtherUser && isNewMessage) {
      // Mark as read in DB immediately so it is never recounted later
      safeRequest(
        () => _supabase.rpc('mark_room_read', params: {'rid': roomId}),
      );
      for (int i = 0; i < list.length; i++) {
        if (list[i].senderId != currentUserId && !list[i].isRead) {
          list[i] = list[i].copyWith(isRead: true);
        }
      }
    }

    // Move room to top and compute exact unread count without doubling
    final room = _chatRooms[roomIndex];
    int nextUnread = room.unreadCount;
    if (isActiveRoom) {
      nextUnread = 0;
    } else if (isNewMessage && isFromOtherUser && !msg.isRead) {
      nextUnread = room.unreadCount + 1;
    }

    final updatedRoom = room.copyWith(
      lastMessage: msg,
      lastActivity: msg.timestamp,
      unreadCount: nextUnread,
    );

    _chatRooms.removeAt(roomIndex);
    _chatRooms.insert(0, updatedRoom);
    notifyListeners();
  }

  void _subscribeToGlobalMessages() {
    if (_hasGlobalSubscription) return;
    _hasGlobalSubscription = true;

    safeRequest(() async {
      _supabase
          .channel('public-messages-global')
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'messages',
            callback: (payload) {
              // Always handle via unified deduped handler so even if a
              // room-specific channel stalled, messages appear in real time
              // (fixes Issue #7).
              _handleIncomingMessagePayload(payload.newRecord);
            },
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'messages',
            callback: (payload) async {
              final m = payload.newRecord;
              // if (m == null) return;
              // print('Global Realtime: UPDATE for message ${m['id']}');

              final msgId = m['id'];
              final roomId = m['room_id'] as String?;

              // FILTER: Only process if this message is in one of the user's rooms
              if (roomId != null) {
                final hasRoom = _chatRooms.any((r) => r.id == roomId);
                if (!hasRoom) {
                  // Message not in user's rooms, ignore
                  return;
                }
              }

              final isDeletedForEveryone = m['deleted_for_everyone'] == true;

              // Check deleted_for which can be List or String (postgres array format)
              final dynamic rawDeletedFor = m['deleted_for'];
              bool isDeletedForMe = false;
              if (rawDeletedFor is List) {
                isDeletedForMe = rawDeletedFor.contains(currentUserId);
              } else if (rawDeletedFor is String) {
                isDeletedForMe = rawDeletedFor.contains(currentUserId);
              }

              if (isDeletedForEveryone || isDeletedForMe) {
                // print(
                //   'Global Realtime: Message $msgId soft-deleted. Updating user rooms.',
                // );
                bool updated = false;

                // 1. Remove from all local message caches (only user's rooms)
                for (final rId in _messages.keys) {
                  final list = _messages[rId];
                  if (list != null) {
                    final index = list.indexWhere((e) => e.id == msgId);
                    if (index != -1) {
                      list.removeAt(index);
                      updated = true;
                    }
                    final roomIndex = _chatRooms.indexWhere((r) => r.id == rId);
                    if (roomIndex != -1) {
                      _chatRooms[roomIndex] = _chatRooms[roomIndex].copyWith(
                        unreadCount: _calcUnread(rId),
                      );
                    }
                  }
                }

                // 2. Update last message in room objects
                for (int i = 0; i < _chatRooms.length; i++) {
                  if (_chatRooms[i].lastMessage?.id == msgId) {
                    _updateRoomLastMessage(_chatRooms[i].id);
                    updated = true;
                  }
                }

                if (updated) notifyListeners();
              }
            },
          )
          .subscribe();
    });
  }

  bool _hasProfilesSubscription = false;

  void _subscribeToProfiles() {
    if (_hasProfilesSubscription) return;
    _hasProfilesSubscription = true;

    safeRequest(() async {
      _supabase
          .channel('public-profiles-status')
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'profiles',
            callback: (payload) {
              final newRecord = payload.newRecord;
              // if (newRecord == null) return;
              final userId = newRecord['id'];

              // FILTER: Only process if this user is a match in one of the current user's rooms
              final hasRoomWithUser = _chatRooms.any(
                (r) => r.matchId == userId,
              );
              if (!hasRoomWithUser) {
                // Not a match for this user, ignore
                return;
              }

              // Update any rooms where matchId matches userId
              bool updated = false;
              for (int i = 0; i < _chatRooms.length; i++) {
                if (_chatRooms[i].matchId == userId) {
                  bool isOnline = false;
                  if (newRecord['last_seen_at'] != null) {
                    final lastSeen = DateTime.parse(
                      newRecord['last_seen_at'],
                    ).toLocal();
                    final diff = DateTime.now().difference(lastSeen);
                    isOnline = diff.inSeconds.abs() < 5;
                  }

                  if (_chatRooms[i].isMatchOnline != isOnline) {
                    _chatRooms[i] = _chatRooms[i].copyWith(
                      isMatchOnline: isOnline,
                    );
                    updated = true;
                  }
                }
              }

              if (updated) notifyListeners();
            },
          )
          .subscribe();
    });
  }

  // ================= LOAD ROOMS =================
  Future<void> _loadChatRooms() async {
    // Ensure we listen for global updates (for chat list ordering)
    _subscribeToGlobalMessages();
    _subscribeToProfiles();

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final rooms = await safeRequest(
        () => _repository.getChatRooms(currentUserId),
      );

      if (rooms != null) {
        _chatRooms = rooms;
      } else {
        _error = 'No internet connection';
      }

      // ... same merge logic as before ...

      // Merge pending messages to update lastMessage/lastActivity
      try {
        final pendingRaw = await _repository.getPendingMessages();
        for (final item in pendingRaw) {
          final roomId = item['roomId'] as String;
          final msgMap = item['message'] as Map<String, dynamic>;
          final msg = ChatMessage.fromMap(msgMap);

          final index = _chatRooms.indexWhere((r) => r.id == roomId);
          if (index != -1) {
            final room = _chatRooms[index];
            // Update if pending is newer (or if no last activity)
            if (room.lastActivity == null ||
                msg.timestamp.isAfter(room.lastActivity!)) {
              _chatRooms[index] = room.copyWith(
                lastMessage: msg,
                lastActivity: msg.timestamp,
              );
            }
          }
        }

        // Re-sort based on updated lastActivity (falling back to createdAt)
        _chatRooms.sort((a, b) {
          final tA = a.lastActivity ?? a.createdAt;
          final tB = b.lastActivity ?? b.createdAt;
          return tB.compareTo(tA);
        });
        startPresence();
      } catch (e) {
        // debugPrint("Error merging pending messages: $e");
      }
    } catch (e) {
      _error = e.toString();
      // debugPrint("chatRooms error: $e");
    }

    _isLoading = false;
    notifyListeners();
  }

  void startPresence() {
    PresenceService().start(
      onSync: (onlineIds) {
        for (int i = 0; i < _chatRooms.length; i++) {
          _chatRooms[i] = _chatRooms[i].copyWith(
            isMatchOnline: onlineIds.contains(_chatRooms[i].matchId),
          );
        }
        notifyListeners();
      },
    );
  }

  Future<void> refreshChatRooms() async => _loadChatRooms();

  Future<void> _flushPendingMessages() async {
    if (_isFlushing || !_isDeviceOnlineLocal()) return;
    _isFlushing = true;
    // print('Provider: Attempting to flush pending messages...');

    try {
      final pendingRaw = await _repository.getPendingMessages();
      if (pendingRaw.isEmpty) {
        // print('Provider: No pending messages to flush.');
        return;
      }

      // print('Provider: Found ${pendingRaw.length} pending messages.');

      for (final item in pendingRaw) {
        final roomId = item['roomId'] as String;
        final msgMap = item['message'] as Map<String, dynamic>;
        final msg = ChatMessage.fromMap(msgMap);

        try {
          // Double check connectivity before each send
          if (!_isDeviceOnlineLocal()) break;

          await safeRequest(() => _repository.sendMessage(msg, roomId));

          if (!_messages.containsKey(roomId)) continue;

          await _repository.removePendingMessage(msg.id);
          final index = _chatRooms.indexWhere((r) => r.id == roomId);
          if (index != -1) {
            _chatRooms[index] = _chatRooms[index].copyWith(
              lastMessage: msg,
              lastActivity: msg.timestamp,
            );
          }
          // print('Provider: Sent pending message ${msg.id}');
        } catch (e) {
          // print('Provider: Error sending pending message ${msg.id}: $e');
          // Stop flushing if network error
          if (_isNetworkError(e)) break;
        }
      }
    } finally {
      _isFlushing = false;
    }
  }

  bool _isNetworkError(dynamic e) {
    final s = e.toString();
    return s.contains('SocketException') ||
        s.contains('Network') ||
        s.contains('ClientException') ||
        s.contains('Connection closed') ||
        s.contains('Failed host lookup');
  }

  bool _isDeviceOnlineLocal() {
    return _lastKnownOnline;
  }

  Future<void> setActiveRoom(String? roomId) async {
    _activeRoomId = roomId;

    await safeRequest(
      () => _supabase
          .from('profiles')
          .update({'active_room_id': roomId})
          .eq('id', currentUserId),
    );
  }

  void clearActiveRoom(String? id) {
    _activeRoomId = null;
  }

  // ================= LOAD MESSAGES (PAGINATED) =================
  Future<void> loadMessages(String roomId) async {
    _activeRoomId = roomId;
    _subscribeToRoom(roomId);

    _isLoading = true;
    notifyListeners();

    // Proactively try to flush whenever entering a room
    _flushPendingMessages();
    _flushPendingDeletes();

    try {
      // 1. Fetch latest page (~2–3 screens worth)
      const pageSize = ChatRepository.defaultMessagePageSize;
      final msgs =
          await safeRequest(
            () => _repository.getChatMessages(roomId, limit: pageSize),
          ) ??
          [];

      _hasMoreMessages[roomId] = msgs.length >= pageSize;

      // 2. Fetch Pending
      final pendingMaps = await _repository.getPendingMessages();
      final pendingMsgs = pendingMaps
          .where((x) => x['roomId'] == roomId)
          .map((x) => ChatMessage.fromMap(x['message']))
          .toList();

      // 3. Merge & deduplicate by ID
      final allMsgs = [...msgs];
      for (final p in pendingMsgs) {
        if (!allMsgs.any((m) => m.id == p.id)) {
          allMsgs.add(p);
        }
      }
      allMsgs.sort((a, b) => a.timestamp.compareTo(b.timestamp));

      // Capture the first unread incoming message BEFORE marking read locally.
      // If none exist, ChatScreen opens at the bottom (latest message).
      final firstUnread = allMsgs
          .where((m) => m.senderId != currentUserId && !m.isRead)
          .firstOrNull;
      _firstUnreadMessageId[roomId] = firstUnread?.id;

      // MARK AS READ LOCALLY FIRST (instant UI)
      final updated = allMsgs.map((m) {
        if (m.senderId != currentUserId && !m.isRead) {
          return m.copyWith(isRead: true);
        }
        return m;
      }).toList();

      _messages[roomId] = updated;
      notifyListeners();

      // THEN update DB in background so read messages aren't recounted later
      safeRequest(
        () => _supabase.rpc('mark_room_read', params: {'rid': roomId}),
      );

      // Reset unread count in chat list
      final index = _chatRooms.indexWhere((r) => r.id == roomId);
      if (index != -1) {
        _chatRooms[index] = _chatRooms[index].copyWith(unreadCount: 0);
        notifyListeners();
      }

      // Try flushing pending messages since we seem to be online
      _flushPendingMessages();
    } catch (e) {
      // Offline fallback: Show pending messages at least
      if (e.toString().contains('SocketException') ||
          e.toString().contains('Network') ||
          e.toString().contains('ClientException')) {
        final pendingMaps = await _repository.getPendingMessages();
        final pendingMsgs = pendingMaps
            .where((x) => x['roomId'] == roomId)
            .map((x) => ChatMessage.fromMap(x['message']))
            .toList();

        if (pendingMsgs.isNotEmpty) {
          _messages[roomId] = pendingMsgs;
          notifyListeners();
        }
      }
      _error = e.toString();
    }

    _isLoading = false;
    notifyListeners();
  }

  /// Lazily loads the next page of older messages when scrolling near the top.
  /// Returns the number of newly prepended messages.
  Future<int> loadOlderMessages(String roomId) async {
    if ((_isLoadingOlder[roomId] ?? false) ||
        !(_hasMoreMessages[roomId] ?? true)) {
      return 0;
    }

    final current = _messages[roomId] ?? [];
    if (current.isEmpty) return 0;

    final oldest = current.first.timestamp;
    const pageSize = ChatRepository.defaultMessagePageSize;

    _isLoadingOlder[roomId] = true;
    notifyListeners();

    int added = 0;
    try {
      final older =
          await safeRequest(
            () => _repository.getChatMessages(
              roomId,
              limit: pageSize,
              before: oldest,
            ),
          ) ??
          [];

      _hasMoreMessages[roomId] = older.length >= pageSize;

      final existingIds = current.map((m) => m.id).toSet();
      final uniqueOlder =
          older.where((m) => !existingIds.contains(m.id)).toList();
      added = uniqueOlder.length;

      if (added > 0) {
        final merged = [...uniqueOlder, ...current];
        merged.sort((a, b) => a.timestamp.compareTo(b.timestamp));
        _messages[roomId] = merged;
      }
    } catch (e) {
      debugPrint('ChatProvider.loadOlderMessages error: $e');
    } finally {
      _isLoadingOlder[roomId] = false;
      notifyListeners();
    }

    return added;
  }

  // void leaveChat() {
  //   _activeRoomId = null;
  // }

  bool canUnsendSelected() {
    if (selectedMessages.isEmpty) return false;

    final roomId = _activeRoomId;
    if (roomId == null) return false;

    final msgs = _messages[roomId] ?? [];

    return selectedMessages.every((id) {
      final msg = msgs.where((m) => m.id == id).firstOrNull;
      return msg != null && msg.senderId == currentUserId;
    });
  }

  Future<void> deleteSelectedForMe() async {
    // print(
    //   'Provider: deleteSelectedForMe called. Selected count: ${selectedMessages.length}',
    // );
    if (selectedMessages.isEmpty) {
      // print('Provider: No messages selected for deletion');
      return;
    }

    if (!isOnline) {
      _error = 'Cannot delete messages while offline';
      notifyListeners();
      return;
    }

    final ids = selectedMessages.toList();
    try {
      await _repository.deleteMessagesForMe(ids);
      // print('Provider: Repository deleteMessagesForMe success');

      final roomId = _activeRoomId;
      if (roomId != null) {
        _messages[roomId]?.removeWhere((m) => ids.contains(m.id));
        // print('Provider: Removed deleted messages locally');
      }

      clearSelection();
      notifyListeners();
    } catch (e) {
      // print('Provider: Error in deleteSelectedForMe: $e');
      final ids = selectedMessages.toList();
      await _repository.savePendingDelete(ids, false);
    }

    _updateRoomLastMessage(_activeRoomId);
    clearSelection();
    notifyListeners();
  }

  Future<void> unsendSelected() async {
    // print(
    //   'Provider: unsendSelected called. Selected count: ${selectedMessages.length}',
    // );
    if (!canUnsendSelected()) {
      // print(
      //   'Provider: canUnsendSelected returned false. Selected count: ${selectedMessages.length}',
      // );
      return;
    }

    if (!isOnline) {
      _error = 'Cannot unsend messages while offline';
      notifyListeners();
      return;
    }

    final ids = selectedMessages.toList();
    final roomId = _activeRoomId;

    // Optimistic remove for me (unsend implies it disappears for me too)
    if (ids.isNotEmpty && roomId != null) {
      _messages[roomId]?.removeWhere((m) => ids.contains(m.id));
    }

    try {
      await safeRequest(() => _repository.unsendMessages(ids));

      if (roomId != null) {}
      // print('Provider: Repository unsendMessages success');
    } catch (e) {
      // print('Provider: Error in unsendSelected: $e');
      await _repository.savePendingDelete(ids, true);
    }

    _updateRoomLastMessage(roomId);
    clearSelection();
    notifyListeners();
  }

  Future<void> _flushPendingDeletes() async {
    if (_isFlushingDeletes || !_isDeviceOnlineLocal()) return;
    _isFlushingDeletes = true;

    try {
      final items = await _repository.getPendingDeletes();
      if (items.isEmpty) return;

      for (final item in items) {
        try {
          if (!_isDeviceOnlineLocal()) break;

          final ids = List<String>.from(item['ids']);
          final unsend = item['unsend'] == true;

          if (unsend) {
            await safeRequest(() => _repository.unsendMessages(ids));
          } else {
            await safeRequest(() => _repository.deleteMessagesForMe(ids));
          }

          // remove locally from all rooms
          for (final roomId in _messages.keys) {
            _messages[roomId]?.removeWhere((m) => ids.contains(m.id));

            _updateRoomLastMessage(roomId);
          }

          await _repository.removePendingDelete(item);
        } catch (e) {
          if (_isNetworkError(e)) break;
        }
      }
    } finally {
      _isFlushingDeletes = false;
      notifyListeners();
    }
  }

  void _updateRoomLastMessage(String? roomId) {
    if (roomId == null) return;

    final msgs = _messages[roomId] ?? [];
    final index = _chatRooms.indexWhere((r) => r.id == roomId);
    if (index == -1) return;

    if (msgs.isEmpty) {
      _chatRooms[index] = _chatRooms[index].copyWith(
        lastMessage: null,
        lastActivity: null,
      );
    } else {
      final last = msgs.last;
      _chatRooms[index] = _chatRooms[index].copyWith(
        lastMessage: last,
        lastActivity: last.timestamp,
      );
    }

    _chatRooms.sort((a, b) {
      final tA = a.lastActivity ?? a.createdAt;
      final tB = b.lastActivity ?? b.createdAt;
      return tB.compareTo(tA);
    });
  }

  Future<void> enterRoom(String roomId) async {
    _activeRoomId = roomId;

    await safeRequest(
      () => _supabase
          .from('profiles')
          .update({'active_room_id': roomId})
          .eq('id', currentUserId),
    );

    await safeRequest(
      () => _supabase.rpc('mark_room_read', params: {'rid': roomId}),
    );
  }

  Future<void> exitRoom() async {
    _activeRoomId = null;

    await safeRequest(
      () => _supabase
          .from('profiles')
          .update({'active_room_id': null})
          .eq('id', currentUserId),
    );
  }

  // ================= REALTIME =================
  void _subscribeToRoom(String roomId) {
    if (_channels.containsKey(roomId)) return;

    final channel = _supabase.channel('room-$roomId');

    safeRequest(() async {
      channel
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'messages',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'room_id',
              value: roomId,
            ),
            callback: (payload) async {
              _handleIncomingMessagePayload(payload.newRecord);
            },
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'messages',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'room_id',
              value: roomId,
            ),
            callback: (payload) async {
              final m = payload.newRecord;
              // if (m == null) return;
              final msgId = m['id'];

              // print('Room Realtime: UPDATE for message $msgId in room $roomId');

              // 1. Handle soft delete updates
              final isDeletedForEveryone = m['deleted_for_everyone'] == true;
              final dynamic rawDeletedFor = m['deleted_for'];
              bool isDeletedForMe = false;
              if (rawDeletedFor is List) {
                isDeletedForMe = rawDeletedFor.contains(currentUserId);
              } else if (rawDeletedFor is String) {
                isDeletedForMe = rawDeletedFor.contains(currentUserId);
              }

              if (isDeletedForEveryone || isDeletedForMe) {
                _messages[roomId]?.removeWhere((msg) => msg.id == msgId);
                final roomIndex = _chatRooms.indexWhere((r) => r.id == roomId);
                if (roomIndex != -1) {
                  _chatRooms[roomIndex] = _chatRooms[roomIndex].copyWith(
                    unreadCount: _calcUnread(roomId),
                  );
                }
                _updateRoomLastMessage(roomId);
                notifyListeners();
                return;
              }

              // 2. Handle read status updates
              final list = _messages[roomId];
              if (list == null) return;

              final index = list.indexWhere((e) => e.id == msgId);
              if (index == -1) return;

              if (list[index].isRead != m['is_read']) {
                list[index] = list[index].copyWith(isRead: m['is_read']);
                final roomIndex = _chatRooms.indexWhere((r) => r.id == roomId);
                if (roomIndex != -1) {
                  _chatRooms[roomIndex] = _chatRooms[roomIndex].copyWith(
                    unreadCount: _calcUnread(roomId),
                  );
                }
                notifyListeners();
              }
            },
          )
          .subscribe();
    });

    _channels[roomId] = channel;
  }

  int _calcUnread(String roomId) {
    final list = _messages[roomId] ?? [];
    final seenIds = <String>{};
    int count = 0;
    for (final m in list) {
      if (m.senderId != currentUserId &&
          m.isRead == false &&
          !m.id.startsWith('local-') &&
          seenIds.add(m.id)) {
        count++;
      }
    }
    return count;
  }

  void toggleSelection(String id) {
    final roomId = _activeRoomId;
    if (roomId != null &&
        !(_messages[roomId]?.any((m) => m.id == id) ?? false)) {
      selectedMessages.remove(id);
      return;
    }

    if (selectedMessages.contains(id)) {
      selectedMessages.remove(id);
    } else {
      selectedMessages.add(id);
    }
    notifyListeners();
  }

  // ================= SEND TEXT =================
  Future<void> sendMessage(
    String roomId,
    String content, {
    String? mediaUrl,
    MessageType messageType = MessageType.text,
    ChatMessage? replyTo,
  }) async {
    if (!isOnline) {
      final tempMsg = ChatMessage(
        id: 'local-${DateTime.now().millisecondsSinceEpoch}',
        senderId: currentUserId,
        receiverId: '',
        content: content,
        mediaUrl: mediaUrl,
        messageType: messageType,
        timestamp: DateTime.now(),
        isRead: false,
      );

      _messages[roomId] = [...(_messages[roomId] ?? []), tempMsg];
      await _repository.savePendingMessage(tempMsg, roomId);

      final index = _chatRooms.indexWhere((r) => r.id == roomId);
      if (index != -1) {
        final updated = _chatRooms.removeAt(index).copyWith(
          lastMessage: tempMsg,
          lastActivity: tempMsg.timestamp,
          unreadCount: 0,
        );
        _chatRooms.insert(0, updated);
      }

      notifyListeners();
      return;
    }

    final room = _chatRooms.firstWhere(
      (r) => r.id == roomId,
      orElse: () => throw Exception("Room not loaded"),
    );

    final tempMsg = ChatMessage(
      id: 'local-${DateTime.now().millisecondsSinceEpoch}',
      senderId: currentUserId,
      receiverId: room.matchId,
      content: content,
      mediaUrl: mediaUrl,
      messageType: messageType,
      timestamp: DateTime.now(),
      isRead: false,
      replyToId: replyTo?.id,
      replyToSenderId: replyTo?.senderId,
      replyToContent: replyTo?.content,
    );

    _messages[roomId] = [...(_messages[roomId] ?? []), tempMsg];

    // Immediately move room to top using sender's local timestamp
    final optimisticIdx = _chatRooms.indexWhere((r) => r.id == roomId);
    if (optimisticIdx != -1) {
      final updated = _chatRooms.removeAt(optimisticIdx).copyWith(
        lastMessage: tempMsg,
        lastActivity: tempMsg.timestamp,
        unreadCount: 0,
      );
      _chatRooms.insert(0, updated);
    }
    notifyListeners();

    try {
      await safeRequest(() => _repository.sendMessage(tempMsg, roomId));
      // Success -> Flush others
      _flushPendingMessages();
    } catch (e) {
      if (e.toString().contains('SocketException') ||
          e.toString().contains('Network') ||
          e.toString().contains('ClientException')) {
        await _repository.savePendingMessage(tempMsg, roomId);
        // Stays in _messages as optimistic.
      } else {
        // debugPrint("Send failed: $e");
        _error = e.toString();
      }
    }
  }

  // ================= MEDIA =================
  Future<void> sendMediaMessage(
    String roomId,
    String mediaUrl,
    MessageType type, {
    String caption = '',
  }) async {
    await sendMessage(roomId, caption, mediaUrl: mediaUrl);
  }

  // ================= REPLY =================
  Future<void> sendReplyMessage(
    String roomId,
    String content,
    ChatMessage replyTo, {
    String? mediaUrl,
    MessageType messageType = MessageType.text,
  }) async {
    await sendMessage(roomId, content, mediaUrl: mediaUrl, replyTo: replyTo);
  }

  void clearSelection() {
    selectedMessages.clear();
    notifyListeners();
  }

  // ================= ROOM CREATION =================
  Future<ChatRoom> getOrCreateChatRoomForMatch(
    String matchId,
    String matchName,
    String matchImage,
    // bool isOnline,
  ) async {
    final roomId = await safeRequest(
      () => _repository.createRoomIfNotExists(currentUserId, matchId),
    );

    final existing = _chatRooms.where((r) => r.id == roomId);
    if (existing.isNotEmpty) return existing.first;

    await safeRequest(
      () => _repository.markMatchAsMessaged(currentUserId, matchId),
    );

    final room = ChatRoom(
      id: roomId ?? '',
      userId: currentUserId,
      matchId: matchId,
      matchName: matchName,
      matchImage: matchImage,
      isMatchOnline: false,
      createdAt: DateTime.now(),
      lastActivity: DateTime.now(),
    );

    _chatRooms = [room, ..._chatRooms];
    notifyListeners();

    return room;
  }

  // ================= BLOCK / REPORT =================
  Future<bool> blockUser(String id) async {
    try {
      final roomId = _activeRoomId;
      if (roomId == null) return false;

      await safeRequest(() => _repository.blockUser(id, roomId));

      _messages.remove(roomId);
      _chatRooms.removeWhere((r) => r.id == roomId);
      _channels[roomId]?.unsubscribe();
      _channels.remove(roomId);

      notifyListeners();
      return true;
    } catch (e) {
      return false;
    }
  }

  Future<bool> reportUser(String id, String reason) async {
    try {
      final roomId = _activeRoomId;
      if (roomId == null) return false;

      await safeRequest(() => _repository.reportUser(id, reason, roomId));

      _messages.remove(roomId);
      _chatRooms.removeWhere((r) => r.id == roomId);
      _channels[roomId]?.unsubscribe();
      _channels.remove(roomId);

      notifyListeners();

      return true;
    } catch (e) {
      return false;
    }
  }

  /// Delete a conversation only for the current user (WhatsApp-style).
  /// Optimistically removes it locally and rolls back if the backend call fails.
  Future<bool> deleteConversation(String roomId) async {
    final roomIndex = _chatRooms.indexWhere((r) => r.id == roomId);
    final removedRoom = roomIndex != -1 ? _chatRooms[roomIndex] : null;
    final removedMessages = _messages[roomId];

    // Optimistic UI update
    if (roomIndex != -1) {
      _chatRooms.removeAt(roomIndex);
    }
    _messages.remove(roomId);
    _channels[roomId]?.unsubscribe();
    _channels.remove(roomId);
    if (_activeRoomId == roomId) {
      _activeRoomId = null;
    }
    notifyListeners();

    try {
      await _repository.deleteConversationForMe(roomId);
      return true;
    } catch (e) {
      debugPrint('ChatProvider.deleteConversation failed: $e');
      // Roll back so the UI matches backend state
      if (removedRoom != null) {
        final insertAt = roomIndex.clamp(0, _chatRooms.length);
        _chatRooms.insert(insertAt, removedRoom);
      }
      if (removedMessages != null) {
        _messages[roomId] = removedMessages;
      }
      notifyListeners();
      return false;
    }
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

  // ================= CLEANUP =================

  /// Clear all chat data (called on logout)
  Future<void> clear() async {
    // Unsubscribe from all channels
    for (final channel in _channels.values) {
      channel.unsubscribe();
    }
    _channels.clear();

    // Cancel connectivity subscription
    _connectivitySub?.cancel();
    _connectivitySub = null;

    // Stop presence channel
    await PresenceService().stop();

    // Clear active room
    clearActiveRoom(_activeRoomId);

    // Reset all state variables
    _chatRooms = [];
    _messages = {};
    _activeRoomId = null;
    _isLoading = false;
    _error = null;
    _isFlushing = false;
    _isFlushingDeletes = false;
    _lastKnownOnline = true;
    _hasGlobalSubscription = false;
    selectedMessages.clear();

    notifyListeners();
  }

  @override
  void dispose() {
    // Unsubscribe from all channels
    for (final channel in _channels.values) {
      channel.unsubscribe();
    }
    _channels.clear();
    _connectivitySub?.cancel();
    PresenceService().stop();
    clearActiveRoom(_activeRoomId);
    super.dispose();
  }
}
