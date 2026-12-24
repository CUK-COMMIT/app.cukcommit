import 'package:cuk_commit/features/matching/models/badge.dart' as custom_badge;
import 'package:cuk_commit/core/services/supabase_storage_service.dart';

class MatchResult {
  final String id; // TARGET USER ID (auth uuid)
  final String rollNo;
  final String name;
  final List<String> images;
  final String bio;
  final List<String> interests;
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
    required this.department,
    required this.year,
    required this.gender,
    this.program,
    this.badges = const [],
  });

  //  COPY 

  MatchResult copyWith({
    String? id,
    String? rollNo,
    String? name,
    List<String>? images,
    String? bio,
    List<String>? interests,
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
      department: department ?? this.department,
      program: program ?? this.program,
      year: year ?? this.year,
      gender: gender ?? this.gender,
      badges: badges ?? this.badges,
    );
  }

  //  SUPABASE PARSE 

  factory MatchResult.fromSupabase(Map<String, dynamic> map) {
  //  PHOTOS 
  final List<String> images = [];
  final rawPhotos = map['profile_photos'];

  if (rawPhotos is List) {
    for (final item in rawPhotos) {
      if (item is Map) {
        final url = item['url'];
        if (url != null && url.toString().isNotEmpty) {
          final path = url.toString();
          images.add(
            path.startsWith('http')
                ? path
                : SupabaseStorageService.publicUrl(path),
          );
        }
      }
    }
  }

  //  INTERESTS 
    final List<String> interests = [];
    final rawInterests = map['profile_interests'];

    if (rawInterests is List) {
      for (final item in rawInterests) {
        if (item is Map) {
          final val = item['interest'];
          if (val != null && val.toString().isNotEmpty) {
            interests.add(val.toString());
          }
        }
      }
    }

    // // ONLINE STATUS 
    // final bool isOnline =
    //     (map['is_online'] is bool ? map['is_online'] : null) ??
    //     (map['is_active'] is bool ? map['is_active'] : null) ??
    //     false;

    //  SAFE STRING HELPER 
    String safeStr(dynamic v) => v == null ? "" : v.toString();

    return MatchResult(
      id: safeStr(map['id']),
      rollNo: safeStr(map['roll_no']),
      name: safeStr(map['name']),
      images: images,
      bio: safeStr(map['bio']),
      interests: interests,
      // isOnline: isOnline,
      department: safeStr(map['department']),
      program: map['program']?.toString(),
      year: safeStr(map['year']),
      gender: safeStr(map['gender']).isEmpty ? "both" : safeStr(map['gender']),
    );
  }


  //  JSON CACHE SERIALIZATION 

  factory MatchResult.fromJson(Map<String, dynamic> json) {
    return MatchResult(
      id: json['id'],
      rollNo: json['rollNo'],
      name: json['name'],
      images: List<String>.from(json['images']),
      bio: json['bio'],
      interests: List<String>.from(json['interests']),
      // isOnline: json['isOnline'],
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
      // 'isOnline': isOnline,
      'department': department,
      'program': program,
      'year': year,
      'gender': gender,
    };
  }

  //  BADGES 

  List<custom_badge.Badge> getPremiumBadges() =>
      badges.where((badge) => badge.isPremium).toList();
}
