class Confession {
  final String id;
  final String? userId; // Nullable to handle public_confessions view obscuring author ids
  final String content;
  final bool isAnonymous;

  /// Display name — null when anonymous
  final String? authorName;

  /// Avatar URL — null when anonymous
  final String? authorAvatarUrl;

  final int likes;
  final bool likedByMe;
  final DateTime createdAt;

  const Confession({
    required this.id,
    this.userId, // removed required
    required this.content,
    required this.isAnonymous,
    this.authorName,
    this.authorAvatarUrl,
    required this.likes,
    required this.likedByMe,
    required this.createdAt,
  });

  factory Confession.fromMap(Map<String, dynamic> map, String currentUserId) {
    final isAnon = map['is_anonymous'] as bool? ?? true;
    final profile = map['profiles'] as Map<String, dynamic>?;
    return Confession(
      id: map['id'] as String,
      userId: map['user_id'] as String?,
      content: map['content'] as String,
      isAnonymous: isAnon,
      authorName: isAnon ? null : (profile?['name'] as String?),
      authorAvatarUrl: isAnon ? null : (profile?['avatar_url'] as String?),
      likes: (map['likes_count'] as int?) ?? 0,
      likedByMe: (map['liked_by_me'] as bool?) ?? false,
      createdAt: map['created_at'] != null
          ? DateTime.parse(map['created_at'] as String)
          : DateTime.now(),
    );
  }

  Confession copyWith({int? likes, bool? likedByMe}) {
    return Confession(
      id: id,
      userId: userId,
      content: content,
      isAnonymous: isAnonymous,
      authorName: authorName,
      authorAvatarUrl: authorAvatarUrl,
      likes: likes ?? this.likes,
      likedByMe: likedByMe ?? this.likedByMe,
      createdAt: createdAt,
    );
  }
}
