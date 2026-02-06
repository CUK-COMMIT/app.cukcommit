import 'package:flutter/material.dart';
import 'package:cuk_commit/features/chat/models/chat_room.dart';
import 'package:cuk_commit/features/matching/models/match_result.dart';
import '../models/notification_model.dart';
import '../repositories/notification_repository.dart';

class NotificationProvider extends ChangeNotifier {
  final NotificationRepository _repository;

  List<NotificationModel> _notifications = [];
  bool _isLoading = false;
  String? _error;

  NotificationProvider({required NotificationRepository repository})
    : _repository = repository {
    fetchNotifications();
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
    } catch (e) {
      _error = e.toString();
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> markAsRead(String id) async {
    await _repository.markNotificationAsRead(id);
    final i = _notifications.indexWhere((n) => n.id == id);
    if (i != -1) _notifications[i].isRead = true;
    notifyListeners();
  }

  Future<void> markAllAsRead() async {
    await _repository.markAllNotificationsAsRead();
    for (var n in _notifications) {
      n.isRead = true;
    }
    notifyListeners();
  }

  Future<void> deleteNotification(String id) async {
    await _repository.deleteNotification(id);
    _notifications.removeWhere((n) => n.id == id);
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
    _notifications = [];
    _isLoading = false;
    _error = null;
    notifyListeners();
  }
}
