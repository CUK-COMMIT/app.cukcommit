enum UpdatePriority { low, medium, high, critical }

class AppUpdate {
  final String id;
  final String title;
  final String content;
  final String? version;
  final UpdatePriority priority;
  final DateTime createdAt;
  final String? imageUrl;
  final String? actionUrl;
  final String? actionLabel;
  bool isRead;

  AppUpdate({
    required this.id,
    required this.title,
    required this.content,
    this.version,
    required this.priority,
    required this.createdAt,
    this.imageUrl,
    this.actionUrl,
    this.actionLabel,
    this.isRead = false,
  });

  // Convert priority enum to string
  static String priorityToString(UpdatePriority priority) {
    switch (priority) {
      case UpdatePriority.low:
        return 'low';
      case UpdatePriority.medium:
        return 'medium';
      case UpdatePriority.high:
        return 'high';
      case UpdatePriority.critical:
        return 'critical';
    }
  }

  // Convert string to priority enum
  static UpdatePriority stringToPriority(String priority) {
    switch (priority.toLowerCase()) {
      case 'low':
        return UpdatePriority.low;
      case 'medium':
        return UpdatePriority.medium;
      case 'high':
        return UpdatePriority.high;
      case 'critical':
        return UpdatePriority.critical;
      default:
        return UpdatePriority.low;
    }
  }

  // Create from Supabase map
  factory AppUpdate.fromMap(Map<String, dynamic> map) {
    // print('🔍 AppUpdate.fromMap - Full map: $map');
    // print('🔍 ID value: ${map['update_id']} (type: ${map['id'].runtimeType})');

    return AppUpdate(
      id: map['update_id']?.toString() ?? '',
      title: map['title'] ?? '',
      content: map['description'] ?? map['content'] ?? '',
      version: map['version'],
      priority: stringToPriority(map['priority'] ?? 'low'),
      createdAt: DateTime.tryParse(map['created_at'] ?? '') ?? DateTime.now(),
      imageUrl: map['image_url'],
      actionUrl: map['action_url'],
      actionLabel: map['action_label'],
      isRead: map['is_read'] ?? false,
    );
  }

  // Convert to map for API
  Map<String, dynamic> toMap() {
    return {
      'update_id': id,
      'title': title,
      'description': content,
      'version': version,
      'priority': priorityToString(priority),
      'created_at': createdAt.toIso8601String(),
      'image_url': imageUrl,
      'action_url': actionUrl,
      'action_label': actionLabel,
      'is_read': isRead,
    };
  }

  // Copy with method
  AppUpdate copyWith({
    String? id,
    String? title,
    String? content,
    String? version,
    UpdatePriority? priority,
    DateTime? createdAt,
    String? imageUrl,
    String? actionUrl,
    String? actionLabel,
    bool? isRead,
  }) {
    return AppUpdate(
      id: id ?? this.id,
      title: title ?? this.title,
      content: content ?? this.content,
      version: version ?? this.version,
      priority: priority ?? this.priority,
      createdAt: createdAt ?? this.createdAt,
      imageUrl: imageUrl ?? this.imageUrl,
      actionUrl: actionUrl ?? this.actionUrl,
      actionLabel: actionLabel ?? this.actionLabel,
      isRead: isRead ?? this.isRead,
    );
  }
}
