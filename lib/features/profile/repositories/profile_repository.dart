import 'dart:convert';
import 'dart:io';

import 'package:cuk_commit/core/services/supabase_storage_service.dart';
import 'package:cuk_commit/core/utils/network_safe.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/pofile_details.dart';
import '../models/profile_photo.dart';

class ProfileRepository {
  final SupabaseClient _client = Supabase.instance.client;

  // Fetch real profile data from Supabase
  Future<ProfileDetails> getProfileDetails(String userId) async {
    final profile = await safeApi(
      () => _client
          .from('profiles')
          .select('''
          id,
          name,
          bio,
          gender,
          relationship_goal,
          match_preference,
          is_profile_completed,
          verification_status,
          department,
          program,
          year,
          created_at
        ''')
          .eq('id', userId)
          .maybeSingle(),
    );

    if (profile != null) {
      final prefs = await safeApi(
        () => _client
            .from('user_preferences')
            .select()
            .eq('user_id', userId)
            .maybeSingle(),
      );

      final badge = await safeApi(
        () => _client
            .from('user_badges')
            .select('badge_id')
            .eq('user_id', userId),
      );

      final bool isPremium = (badge as List?)?.isNotEmpty ?? false;

      final details = ProfileDetails.fromMap({
        'id': profile['id'],
        'name': profile['name'],
        'bio': profile['bio'],
        'gender': profile['gender'],
        'relationship_goal': profile['relationship_goal'],
        'match_preference': profile['match_preference'] ?? 'both',
        'is_profile_completed': profile['is_profile_completed'] ?? false,
        'verification_status': profile['verification_status'],
        'department': profile['department'],
        'program': profile['program'],
        'year': profile['year'],
        'is_premium': isPremium,
        'joined_at': DateTime.parse(profile['created_at']),
        'preferences': {
          'preferred_gender': prefs?['preferred_gender'] ?? 'all',
          'preferred_years': List<String>.from(prefs?['preferred_years'] ?? []),
          'preferred_departments': List<String>.from(
            prefs?['preferred_departments'] ?? [],
          ),
          'preferred_programs': List<String>.from(
            prefs?['preferred_programs'] ?? [],
          ),
        },
      });

      // Cache it
      await saveProfileToCache(details);
      return details;
    }

    // Fallback to cache
    final cached = await getProfileFromCache(userId);
    if (cached != null) return cached;

    throw Exception('Profile not found');
  }

  // Fetch user photos from Supabase
  Future<List<ProfilePhoto>> getUserPhotos(String userId) async {
    try {
      final res = await safeApi(
        () => _client
            .from('profile_photos')
            .select('id, url, is_primary, slot_index, created_at')
            .eq('user_id', userId)
            .order('slot_index'),
      );

      if (res != null) {
        final photos = (res as List).map((photo) {
          return ProfilePhoto(
            id: photo['id'],
            url: photo['url'],
            isPrimary: photo['is_primary'] ?? false,
            uploadDate: photo['created_at'] != null
                ? (photo['created_at'] is DateTime
                      ? photo['created_at']
                      : DateTime.parse(photo['created_at']))
                : DateTime.now(),
          );
        }).toList();

        await savePhotosToCache(userId, photos);
        return photos;
      }

      return await getPhotosFromCache(userId);
    } catch (e) {
      // print('Error fetching user photos: $e');
      return await getPhotosFromCache(userId);
    }
  }

  Future<void> updateProfile(ProfileDetails details) async {
    try {
      final user = _client.auth.currentUser;
      if (user == null) throw Exception('Not logged in');

      await safeApi(
        () => _client
            .from('profiles')
            .update({
              'name': details.name,
              'bio': details.bio,
              'gender': details.gender,
              'relationship_goal': details.relationshipGoal,
              'department': details.department,
              'program': details.program,
              'year': details.year,
              'match_preference': details.matchPreference,
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('id', user.id),
      );

      try {
        await _client.functions.invoke(
          'generateEmbedding',
          body: {'user_id': user.id},
        );
      } catch (_) {
        // A failed embedding shouldn't block saving the profile.
      }
    } catch (e) {
      // print('Error updating profile: $e');
      throw Exception('Failed to update profile');
    }
  }

  /// Uploads a new primary profile photo (slot 0) and removes the previous
  /// primary photo row + storage object if one exists.
  Future<List<ProfilePhoto>> setPrimaryProfilePhoto(File file) async {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception('Not logged in');

    // Remove existing primary photo(s) from DB + Storage first
    final existing = await safeApi(
      () => _client
          .from('profile_photos')
          .select('id, url')
          .eq('user_id', user.id)
          .eq('is_primary', true),
    );

    if (existing != null && existing.isNotEmpty) {
      for (final row in existing) {
        final path = row['url'] as String?;
        if (path != null && path.isNotEmpty && !path.startsWith('http')) {
          try {
            await SupabaseStorageService.deleteByPath(path);
          } catch (e) {
            debugPrint('Failed deleting old pfp from storage: $e');
          }
        }
      }
      await safeApi(
        () => _client
            .from('profile_photos')
            .delete()
            .eq('user_id', user.id)
            .eq('is_primary', true),
      );
    }

    // Upload new primary photo to slot 0
    final storagePath = await SupabaseStorageService.uploadUserPhoto(
      file: file,
      uid: user.id,
      slotIndex: 0,
    );

    await safeApi(
      () => _client.from('profile_photos').insert({
        'user_id': user.id,
        'url': storagePath,
        'is_primary': true,
        'slot_index': 0,
      }),
    );

    return getUserPhotos(user.id);
  }

  /// Removes the user's primary profile photo completely from Supabase DB
  /// and Storage.
  Future<List<ProfilePhoto>> removePrimaryProfilePhoto() async {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception('Not logged in');

    final existing = await safeApi(
      () => _client
          .from('profile_photos')
          .select('id, url')
          .eq('user_id', user.id)
          .eq('is_primary', true),
    );

    if (existing != null && existing.isNotEmpty) {
      for (final row in existing) {
        final path = row['url'] as String?;
        if (path != null && path.isNotEmpty && !path.startsWith('http')) {
          try {
            await SupabaseStorageService.deleteByPath(path);
          } catch (e) {
            debugPrint('Failed deleting pfp from storage: $e');
          }
        }
      }

      await safeApi(
        () => _client
            .from('profile_photos')
            .delete()
            .eq('user_id', user.id)
            .eq('is_primary', true),
      );
    }

    return getUserPhotos(user.id);
  }

  Future<void> updatePhotos(List<ProfilePhoto> photos) async {
    try {
      final user = _client.auth.currentUser;
      if (user == null) throw Exception('Not logged in');

      // This would typically involve uploading photos to storage
      // and updating the profile_photos table
      // Implementation depends on your specific requirements
      await Future.delayed(const Duration(milliseconds: 300));
    } catch (e) {
      // print('Error updating photos: $e');
      throw Exception('Failed to update photos');
    }
  }

  Future<void> updatePreferences(Map<String, dynamic> preferences) async {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception('Not logged in');

    await safeApi(
      () => _client.from('user_preferences').upsert({
        'user_id': user.id,
        'preferred_gender': preferences['preferred_gender'],
        'preferred_years': preferences['preferred_years'],
        'preferred_departments': preferences['preferred_departments'],
        'preferred_programs': preferences['preferred_programs'],
        'updated_at': DateTime.now().toIso8601String(),
      }),
    );
  }

  Future<void> upgradeToPremium() async {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception('Not logged in');

    // Find any premium badge
    final badge = await safeApi(
      () => _client
          .from('premium_badges')
          .select('id')
          .eq('is_premium', true)
          .limit(1)
          .maybeSingle(),
    );

    if (badge == null) throw Exception('No premium badge found');

    await safeApi(
      () => _client.from('user_badges').upsert({
        'user_id': user.id,
        'badge_id': badge['id'],
      }),
    );
  }

  Future<void> deleteAccount() async {
    try {
      final user = _client.auth.currentUser;
      if (user == null) throw Exception('Not logged in');

      // Mark account as inactive instead of deleting
      await safeApi(
        () => _client
            .from('profiles')
            .update({'is_active': false})
            .eq('id', user.id),
      );

      // Sign out the user
      await safeApi(() => _client.auth.signOut());
    } catch (e) {
      // print('Error deleting account: $e');
      throw Exception('Failed to delete account');
    }
  }

  // ================= CACHING =================

  Future<void> saveProfileToCache(ProfileDetails profile) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'cached_profile_${profile.id}',
        jsonEncode(profile.toMap()),
      );
    } catch (e) {
      // print('Error saving profile to cache: $e');
    }
  }

  Future<ProfileDetails?> getProfileFromCache(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = prefs.getString('cached_profile_$userId');
      if (jsonStr == null) return null;
      return ProfileDetails.fromMap(jsonDecode(jsonStr));
    } catch (e) {
      // print('Error fetching profile from cache: $e');
      return null;
    }
  }

  Future<void> savePhotosToCache(
    String userId,
    List<ProfilePhoto> photos,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final List<Map<String, dynamic>> maps = photos
          .map(
            (p) => {
              'id': p.id,
              'url': p.url,
              'is_primary': p.isPrimary,
              'created_at': p.uploadDate.toIso8601String(),
            },
          )
          .toList();

      await prefs.setString('cached_photos_$userId', jsonEncode(maps));
    } catch (e) {
      // print('Error saving photos to cache: $e');
    }
  }

  Future<List<ProfilePhoto>> getPhotosFromCache(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = prefs.getString('cached_photos_$userId');
      if (jsonStr == null) return [];

      final List<dynamic> maps = jsonDecode(jsonStr);
      return maps
          .map(
            (m) => ProfilePhoto(
              id: m['id'],
              url: m['url'],
              isPrimary: m['is_primary'],
              uploadDate: DateTime.parse(m['created_at']),
            ),
          )
          .toList();
    } catch (e) {
      // print('Error fetching photos from cache: $e');
      return [];
    }
  }

  Future<void> updateLastSeen() async {
    final user = _client.auth.currentUser;
    if (user == null) return;

    // print("Updating last_seen_at for ${user.id}");

    try {
      await safeApi(
        () => _client
            .from('profiles')
            .update({'last_seen_at': DateTime.now().toUtc().toIso8601String()})
            .eq('id', user.id),
      );
      // print("Updated last_seen_at success");
    } catch (e) {
      // print("Error updating last_seen_at: $e");
    }
  }
}
