enum NotificationType {
  like,
  match,
  message,
  system,
}

class NotificationModel {
  final String id;
  final NotificationType type;
  final String title;
  final String message;
  final String time;

  // CRITICAL FIELDS FOR NAVIGATION
  final String? targetUserId; // for like & match
  final String? roomId;       // for message
  final String? messageId;    // for linking notification to a specific message
  final String? image;        // profile photo URL

  bool isRead;

  NotificationModel({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    required this.time,
    this.targetUserId,
    this.roomId,
    this.messageId,
    this.image,
    this.isRead = false,
  });

  // ---------------- TYPE CONVERSION ----------------

  static String typeToString(NotificationType type) {
    switch (type) {
      case NotificationType.like:
        return 'like';
      case NotificationType.match:
        return 'match';
      case NotificationType.message:
        return 'message';
      case NotificationType.system:
        return 'system';
    }
  }

  static NotificationType stringToType(String type) {
    switch (type) {
      case 'like':
        return NotificationType.like;
      case 'match':
        return NotificationType.match;
      case 'message':
        return NotificationType.message;
      case 'system':
      default:
        return NotificationType.system;
    }
  }

  // ---------------- FROM API ----------------

  factory NotificationModel.fromMap(Map<String, dynamic> map) {
    return NotificationModel(
      id: map['id'] ?? '',
      type: stringToType(map['type']),
      title: map['title'] ?? '',
      message: map['message'] ?? '',
      time: map['time'] ?? '',
      image: map['image'],
      targetUserId: map['target_user_id'] ?? map['actor_id'],  // fallback to actor_id
      roomId: map['room_id'],               // REQUIRED
      messageId: map['message_id'],
      isRead: map['is_read'] ?? false,
    );
  }

  // ---------------- TO API ----------------

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'type': typeToString(type),
      'title': title,
      'message': message,
      'time': time,
      'image': image,
      'target_user_id': targetUserId,
      'room_id': roomId,
      'message_id': messageId,
      'is_read': isRead,
    };
  }

  // ---------------- COPY ----------------

  NotificationModel copyWith({
    String? id,
    NotificationType? type,
    String? title,
    String? message,
    String? time,
    String? image,
    String? targetUserId,
    String? roomId,
    String? messageId,
    bool? isRead,
  }) {
    return NotificationModel(
      id: id ?? this.id,
      type: type ?? this.type,
      title: title ?? this.title,
      message: message ?? this.message,
      time: time ?? this.time,
      image: image ?? this.image,
      targetUserId: targetUserId ?? this.targetUserId,
      roomId: roomId ?? this.roomId,
      messageId: messageId ?? this.messageId,
      isRead: isRead ?? this.isRead,
    );
  }
}
