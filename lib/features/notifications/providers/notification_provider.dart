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

  // Getters
  List<NotificationModel> get notifications => _notifications;
  bool get isLoading => _isLoading;
  String? get error => _error;
  int get unreadCount => _notifications.where((n) => !n.isRead).length;

  // Fetch all notifications
  Future<void> fetchNotifications() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _notifications = await _repository.getNotifications();
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Mark a notification as read
  Future<void> markAsRead(String notificationId) async {
    try {
      await _repository.markNotificationAsRead(notificationId);

      //Upadte local state
      final index = _notifications.indexWhere((n) => n.id == notificationId);
      if (index != -1) {
        _notifications[index].isRead = true;
        notifyListeners();
      }
    } catch (e) {
      _error = e.toString();
    }
  }

  // Mark all notifications as read
  Future<void> markAllAsRead() async {
    try {
      await _repository.markAllNotificationsAsRead();

      //Update local state
      for (var notification in _notifications) {
        notification.isRead = true;
      }
      notifyListeners();
    } catch (e) {
      _error = e.toString();
    }
  }

  // Delete a notfication
  Future<void> deleteNotification(String notificationId) async {
    try {
      await _repository.deleteNotification(notificationId);

      //Update local state
      _notifications.removeWhere((n) => n.id == notificationId);
      notifyListeners();
    } catch (e) {
      _error = e.toString();
    }
  }

  // Delete all notifications
  Future<void> deleteAllNotifications() async {
    try {
      await _repository.deleteAllNotifications();

      //Update local state
      _notifications.clear();
      notifyListeners();
    } catch (e) {
      _error = e.toString();
    }
  }

  // Add methods to get related data
  Future<MatchResult?> getMatchForNotification(String notificationId) async {
    try {
      return await _repository.getMatchDataForNotification(notificationId);
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return null;
    }
  }

  Future<ChatRoom?> getChatRoomForNotification(String notificationId) async {
    try {
      return await _repository.getChatRoomForNotification(notificationId);
    } catch (e) {
      _error = e.toString(); 
      notifyListeners();
      return null;
    }
  }

  // Clear error
  void clearError() {
    _error = null;
    notifyListeners();
  }
}
