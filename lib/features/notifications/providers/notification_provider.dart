import 'package:cuk_commit/features/chat/models/chat_room.dart';
import 'package:cuk_commit/features/matching/models/match_result.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/notification_model.dart';
import '../repositories/notification_repository.dart';

class NotificationProvider extends ChangeNotifier {
  final NotificationRepository _repository;
  final SupabaseClient _supabase = Supabase.instance.client;

  List<NotificationModel> _notifications = [];
  bool _isLoading = false;
  String? _error;
  RealtimeChannel? _channel;

  NotificationProvider({required NotificationRepository repository})
    : _repository = repository {
    fetchNotifications();
    _subscribeToNotifications();
  }

  void _subscribeToNotifications() {
    final uid = _supabase.auth.currentUser?.id;
    if (uid == null || _channel != null) return;

    _channel = _supabase
        .channel('user-notifications-$uid')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: uid,
          ),
          callback: (payload) {
            final item = NotificationModel.fromMap(payload.newRecord);
            if (!_notifications.any((n) => n.id == item.id)) {
              _notifications.insert(0, item);
              notifyListeners();
            }
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.delete,
          schema: 'public',
          table: 'notifications',
          callback: (payload) {
            final deletedId = payload.oldRecord['id'];
            if (deletedId != null) {
              final before = _notifications.length;
              _notifications.removeWhere((n) => n.id == deletedId);
              if (_notifications.length != before) {
                notifyListeners();
              }
            }
          },
        )
        .subscribe();
  }

  List<NotificationModel> get notifications => _notifications;
  bool get isLoading => _isLoading;
  String? get error => _error;
  int get unreadCount => _notifications.where((n) => !n.isRead).length;

  Future<void> fetchNotifications() async {
    _isLoading = true;
    notifyListeners();

    try {
      _notifications = await _repository.getNotifications();
      _subscribeToNotifications();
    } catch (e) {
      _error = e.toString();
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> markAsRead(String id) async {
    // print("Marking as read (in notification Provider): $id");
    await _repository.markNotificationAsRead(id);
    final i = _notifications.indexWhere((n) => n.id == id);
    if (i != -1) _notifications[i].isRead = true;
    // print("Marked as read (in notification Provider): $id");
    notifyListeners();
  }

  Future<void> markAllAsRead() async {
    // print("Marking all as read (in notification Provider)");
    await _repository.markAllNotificationsAsRead();
    for (var n in _notifications) {
      n.isRead = true;
    }
    // print("Marked all as read (in notification Provider)");
    notifyListeners();
  }

  Future<void> deleteNotification(String id) async {
    // print("Deleting notification (in notification Provider): $id");
    await _repository.deleteNotification(id);
    _notifications.removeWhere((n) => n.id == id);
    // print("Deleted notification (in notification Provider): $id");
    notifyListeners();
  }
  Future<void> deleteAllNotification() async {
    // print("Deleting notification (in notification Provider): $id");
    await _repository.deleteAllNotifications();
    _notifications.clear();
    // print("Deleted notification (in notification Provider): $id");
    notifyListeners();
  }

  Future<MatchResult?> getMatchForNotification(NotificationModel n) async {
    if (n.targetUserId == null) return null;
    return _repository.getMatchByUserId(n.targetUserId!);
  }

  Future<ChatRoom?> getChatRoomForNotification(NotificationModel n) async {
    if (n.roomId == null) return null;
    return _repository.getChatRoomById(n.roomId!);
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }

  /// Clear all notification data (called on logout)
  void clear() {
    _channel?.unsubscribe();
    _channel = null;
    _notifications = [];
    _isLoading = false;
    _error = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _channel?.unsubscribe();
    _channel = null;
    super.dispose();
  }
}
