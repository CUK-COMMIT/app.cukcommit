import 'package:cuk_commit/features/matching/models/badge.dart' as custom_badge;
import 'package:cuk_commit/core/services/supabase_storage_service.dart';

class MatchResult {
  final String id; // TARGET USER ID (auth uuid)
  final String rollNo;
  final String name;
  final List<String> images;
  final String bio;
  final List<String> interests;
  final bool isOnline;
  final String department;
  final String? program;
  final String year;
  final String gender;
  final List<custom_badge.Badge> badges;

  const MatchResult({
    required this.id,
    required this.rollNo,
    required this.name,
    required this.images,
    required this.bio,
    required this.interests,
    required this.isOnline,
    required this.department,
    this.program,
    required this.year,
    required this.gender,
    this.badges = const [],
  });

  // ---------------- COPY ----------------

  MatchResult copyWith({
    String? id,
    String? rollNo,
    String? name,
    List<String>? images,
    String? bio,
    List<String>? interests,
    bool? isOnline,
    String? department,
    String? program,
    String? year,
    String? gender,
    List<custom_badge.Badge>? badges,
  }) {
    return MatchResult(
      id: id ?? this.id,
      rollNo: rollNo ?? this.rollNo,
      name: name ?? this.name,
      images: images ?? this.images,
      bio: bio ?? this.bio,
      interests: interests ?? this.interests,
      isOnline: isOnline ?? this.isOnline,
      department: department ?? this.department,
      program: program ?? this.program,
      year: year ?? this.year,
      gender: gender ?? this.gender,
      badges: badges ?? this.badges,
    );
  }

  // ---------------- SUPABASE PARSE ----------------

  factory MatchResult.fromSupabase(Map<String, dynamic> map) {
    final rawPhotos = map['profile_photos'];
    final images = (rawPhotos is List)
        ? rawPhotos
            .map((e) => e is Map<String, dynamic> ? e['url'] : null)
            .where((u) => u != null)
            .map((u) {
              final path = u.toString();
              if (path.startsWith('http')) return path;
              return SupabaseStorageService.publicUrl(path);
            })
            .toList()
        : <String>[];

    final rawInterests = map['profile_interests'];
    final interests = (rawInterests is List)
        ? rawInterests
            .map((e) => e is Map<String, dynamic> ? e['interest'] : null)
            .where((x) => x != null)
            .map((x) => x.toString())
            .toList()
        : <String>[];

    final bool isOnline =
        (map['is_online'] as bool?) ?? (map['is_active'] as bool?) ?? false;

    return MatchResult(
      id: map['id'].toString(),
      rollNo: (map['roll_no'] ?? "").toString(),
      name: (map['name'] ?? "").toString(),
      images: images,
      bio: (map['bio'] ?? "").toString(),
      interests: interests,
      isOnline: isOnline,
      department: (map['department'] ?? "").toString(),
      program: map['program']?.toString(),
      year: (map['year'] ?? "").toString(),
      gender: (map['gender'] ?? "both").toString(),
    );
  }

  // ---------------- JSON CACHE SERIALIZATION ----------------

  factory MatchResult.fromJson(Map<String, dynamic> json) {
    return MatchResult(
      id: json['id'],
      rollNo: json['rollNo'],
      name: json['name'],
      images: List<String>.from(json['images']),
      bio: json['bio'],
      interests: List<String>.from(json['interests']),
      isOnline: json['isOnline'],
      department: json['department'],
      program: json['program'],
      year: json['year'],
      gender: json['gender'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'rollNo': rollNo,
      'name': name,
      'images': images,
      'bio': bio,
      'interests': interests,
      'isOnline': isOnline,
      'department': department,
      'program': program,
      'year': year,
      'gender': gender,
    };
  }

  // ---------------- BADGES ----------------

  List<custom_badge.Badge> getPremiumBadges() =>
      badges.where((badge) => badge.isPremium).toList();
}
