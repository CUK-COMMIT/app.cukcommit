import 'dart:async';
import 'package:cuk_commit/features/chat/models/chat_message.dart';
import 'package:cuk_commit/features/chat/models/chat_room.dart';
import 'package:cuk_commit/features/matching/models/match_result.dart';

import '../models/notification_model.dart';

class NotificationRepository {
  // Simulate a database or API with a list of notifications
  final List<NotificationModel> _notifications = [
    NotificationModel(
      id: '1',
      type: NotificationType.match,
      title: 'Match Found',
      message: 'You have a new match with Jane Doe',
      image:
          "https://images.unsplash.com/photo-1511485977113-f34c92461ad9?ixlib=rb-4.0.3&ixid=M3wxMjA3fDB8MHxwaG90by1wYWdlfHx8fGVufDB8fHx8fA%3D%3D&auto=format&fit=crop&w=1170&q=80",
      time: "2 minutes ago",
    ),
    NotificationModel(
      id: '2',
      type: NotificationType.message,
      title: 'New Message',
      message: 'You have a new message from Jane Doe',
      image:
          "https://images.unsplash.com/photo-1511485977113-f34c92461ad9?ixlib=rb-4.0.3&ixid=M3wxMjA3fDB8MHxwaG90by1wYWdlfHx8fGVufDB8fHx8fA%3D%3D&auto=format&fit=crop&w=1170&q=80",
      time: "1 hour ago",
    ),
    NotificationModel(
      id: '3',
      type: NotificationType.system,
      title: 'Chat Reminder',
      message: 'You have a new chat reminder',
      image:
          "https://images.unsplash.com/photo-1511485977113-f34c92461ad9?ixlib=rb-4.0.3&ixid=M3wxMjA3fDB8MHxwaG90by1wYWdlfHx8fGVufDB8fHx8fA%3D%3D&auto=format&fit=crop&w=1170&q=80",
      time: "3 days ago",
    ),
  ];

  // Get all notifications
  Future<List<NotificationModel>> getNotifications() async {
    await Future.delayed(const Duration(milliseconds: 2));
    return _notifications;
  }

  // Mark a notification as read
  Future<void> markNotificationAsRead(String notificationId) async {
    await Future.delayed(const Duration(milliseconds: 2));
    final index = _notifications.indexWhere((n) => n.id == notificationId);
    if (index != -1) {
      _notifications[index].isRead = true;
    }
  }

  // Mark all notifications as read
  Future<void> markAllNotificationsAsRead() async {
    await Future.delayed(const Duration(milliseconds: 2));
    _notifications.forEach((notification) => notification.isRead = true);
  }

  // Delete a notification
  Future<void> deleteNotification(String notificationId) async {
    await Future.delayed(const Duration(milliseconds: 2));
    _notifications.removeWhere(
      (notification) => notification.id == notificationId,
    );
  }

  // Delete all notifications
  Future<void> deleteAllNotifications() async {
    await Future.delayed(const Duration(milliseconds: 2));
    _notifications.clear();
  }

  // Add a new notification (for testing)
  Future<void> addNotification(NotificationModel notification) async {
    await Future.delayed(const Duration(milliseconds: 2));

    _notifications.insert(0, notification);
  }

  // Get match data for a match notification
  Future<MatchResult> getMatchDataForNotification(String notificationId) async {
    // In production, fetch from backend
    // For now, return a mock match
    await Future.delayed(const Duration(milliseconds: 2));

    // Find the notification
    final notification = _notifications.firstWhere(
      (n) => n.id == notificationId && n.type == NotificationType.match,
      orElse: () => throw Exception('Match notification not found'),
    );

    // Extract name from notification message
    final name = notification.message.split(' ')[2].replaceAll("!", "");

    // Return match data
    return MatchResult(
      id: 'match-${notification.id}',
      rollNo: "23UMATH002",
      gender: 'Male', // remove gender and roll no from notification
      name: name,
      bio: "You are what my heart desires!",
      images: ['https://images.unsplash.com/photo-1494790108377-be9c29b29330'],
      interests: ["Music", "Movies", "Books", "Travel", "Food", "Gaming"],
      isOnline: true,
      department: "Mathematics",
      program: "UG",
      year: '3',
    );
  }

  // Get chat room for a message notification 
  Future<ChatRoom> getChatRoomForNotification(String notificationId) async {
    // In production, fetch thid from backend
    // for now, return a mock chat room
    await Future.delayed(const Duration(milliseconds: 2));

    // Find the notification
    final notification = _notifications.firstWhere(
      (n) => n.id == notificationId && n.type == NotificationType.message,
      orElse: () => throw Exception('Message notification not found'),
    );

    // Extract name from notification message
    final name = notification.message.split(' ')[0];

    // Return chat room
    return ChatRoom(
      id: 'chat-${notification.id}',
      userId: 'user-${notification.id}',
      matchId: 'match-${notification.id}',
      matchName: name,
      matchImage: notification.image ?? 'https://images.unsplash.com/photo-1494790108377-be9c29b29330',
      isMatchOnline: true,
      createdAt: DateTime.now().subtract(const Duration(days: 7)),
      lastActivity: DateTime.now().subtract(const Duration(hours: 3)),
      lastMessage: ChatMessage(
        id: 'message-${notification.id}',
        senderId: 'user-${notification.id}',
        receiverId: 'match-${notification.id}',
        content: 'Hello, how are you?',
        timestamp: DateTime.now().subtract(const Duration(hours: 3)),
        isRead: false,
      ),
      unreadCount: 1,
    );
  }
}
