import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cuk_commit/core/utils/network_safe.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:firebase_messaging/firebase_messaging.dart';


class OnboardingRepository {
  final SupabaseClient _client = Supabase.instance.client;

  // ============================
  // Profile core info
  // ============================

  /// Step values:
  /// 0 = profile setup
  /// 1 = photo upload
  /// 2 = interests
  /// 3 = student verification
  /// 4 = completed (profile ready)
  Future<void> saveUserProfileData({
    required String name,
    required String gender,
    required String relationshipGoal,
    required String matchPreference,
    String? bio,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw Exception("User not logged in (Supabase session missing)");
    }

    await safeApi(
      () => _client.from("profiles").upsert({
        "id": user.id,
        "name": name.trim(),
        "email": user.email ?? "",
        "bio": bio?.trim(),
        "gender": gender.trim(),
        "relationship_goal": relationshipGoal.trim(),
        "match_preference": matchPreference.trim(),

        // onboarding progress
        "onboarding_step": 1, // next = photo upload
        "is_profile_completed": false,

        // student verification
        "verification_status": "unverified",

        "updated_at": DateTime.now().toIso8601String(),
      }),
    );

    try {
      await _client.functions.invoke(
        'generateEmbedding',
        body: {'user_id': user.id},
      );
    } catch (_) {
      // A failed embedding shouldn't block saving the profile.
    }
  }

  // ============================
  // Onboarding step control
  // ============================

  Future<void> setOnboardingStep(int step) async {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception("User not logged in");

    await safeApi(
      () => _client
          .from("profiles")
          .update({
            "onboarding_step": step,
            "updated_at": DateTime.now().toIso8601String(),
          })
          .eq("id", user.id),
    );
  }

  /// Used by AuthGate
  Future<Map<String, dynamic>?> getOnboardingState() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;

    final state = await safeApi<Map<String, dynamic>?>(() async {
      return await _client
          .from("profiles")
          .select("is_profile_completed, onboarding_step, verification_status")
          .eq("id", user.id)
          .maybeSingle();
    });

    if (state != null) {
      // Cache the state for offline access
      await _cacheOnboardingState(user.id, state);
      return state;
    }

    // If network failed, try to return cached state
    return await _getCachedOnboardingState(user.id);
  }

  Future<void> _cacheOnboardingState(
    String userId,
    Map<String, dynamic> state,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('onboarding_state_$userId', jsonEncode(state));
    } catch (e) {
      // Ignore cache errors
    }
  }

  Future<Map<String, dynamic>?> _getCachedOnboardingState(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getString('onboarding_state_$userId');
      if (cached != null) {
        return jsonDecode(cached) as Map<String, dynamic>;
      }
    } catch (e) {
      // Ignore cache errors
    }
    return null;
  }

  Future<bool> isProfileCompleted() async {
    final user = _client.auth.currentUser;
    if (user == null) return false;

    final res = await safeApi(
      () => _client
          .from("profiles")
          .select("is_profile_completed")
          .eq("id", user.id)
          .maybeSingle(),
    );

    if (res == null) return false;
    return (res["is_profile_completed"] ?? false) == true;
  }

  Future<void> _registerPushTokenIfNeeded() async {
    final user = _client.auth.currentUser;
    if (user == null) return;

    final token = await FirebaseMessaging.instance.getToken();
    if (token == null) return;

    await safeApi(
      () => _client.from('user_push_tokens').upsert({
        'user_id': user.id,
        'fcm_token': token,
        'updated_at': DateTime.now().toIso8601String(),
      }),
    );
  }


  // ============================
  // Photos (DB table: profile_photos)
  // ============================

  Future<void> upsertPhotoSlot({
    required int slotIndex,
    required String url,
    bool isPrimary = false,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception("User not logged in");

    await safeApi(
      () => _client.from("profile_photos").upsert({
        "user_id": user.id,
        "slot_index": slotIndex,
        "url": url,
        "is_primary": isPrimary,
      }),
    );
  }

  Future<void> deletePhotoSlot({required int slotIndex}) async {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception("User not logged in");

    await safeApi(
      () => _client
          .from("profile_photos")
          .delete()
          .eq("user_id", user.id)
          .eq("slot_index", slotIndex),
    );
  }

  Future<List<Map<String, dynamic>>> getMyPhotos() async {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception("User not logged in");

    final res = await safeApi(
      () => _client
          .from("profile_photos")
          .select("slot_index, url, is_primary")
          .eq("user_id", user.id)
          .order("slot_index", ascending: true),
    );

    if (res == null) return [];

    return List<Map<String, dynamic>>.from(res);
  }

  /// Called after user has >=2 photos and clicks next
  Future<void> completePhotoStep() async {
    await setOnboardingStep(2); // next = interests
  }

  // ============================
  // Interests (DB table: profile_interests)
  // ============================

  Future<void> saveInterests(List<String> interests) async {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception("User not logged in");

    final cleaned = interests
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();

    // delete old
    final  res = await safeApi(
      () => _client.from("profile_interests").delete().eq("user_id", user.id),
    );

    if (kDebugMode) debugPrint("delete res: $res");
    // insert new
    if (cleaned.isNotEmpty) {
      final res2 = await safeApi(
        () => _client
            .from("profile_interests")
            .insert(
              cleaned
                  .map((interest) => {"user_id": user.id, "interest": interest})
                  .toList(),
            ),
      );
      if (kDebugMode) debugPrint("insert res: $res2");
    }
  }

  Future<void> markInterestsCompleted() async {
    await setOnboardingStep(3); // next = student verification
  }

  Future<List<String>> getMyInterests() async {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception("User not logged in");

    final res = await safeApi(
      () => _client
          .from("profile_interests")
          .select("interest")
          .eq("user_id", user.id),
    );

    if (res == null) return [];

    return List<String>.from(res.map((row) => row["interest"] as String));
  }

  // ============================
  // Student Verification
  // ============================

  /// Save student verification info into profiles table.
  /// (You can also create a separate table later if needed.)
  Future<void> saveStudentVerification({
    required String rollNo,
    required String department,
    required String year,
    required String program, // UG / PG / PhD
    required String idPhotoUrl, // upload to Supabase Storage first
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception("User not logged in");

    await safeApi(
      () => _client
          .from("profiles")
          .update({
            "roll_no": rollNo.trim(),
            "department": department.trim(),
            "year": year.trim(),
            "program": program.trim(),
            "student_id_photo_url": idPhotoUrl.trim(),
            "verification_status": "completed",
            "is_profile_completed": true,

            "updated_at": DateTime.now().toIso8601String(),
          })
          .eq("id", user.id),
    );

    await _registerPushTokenIfNeeded();
  }

  /// After submitting student verification
  Future<void> markStudentVerificationSubmitted() async {
    await setOnboardingStep(4); // completed onboarding

  }

  // ============================
  // Final step: mark profile completed
  // ============================

  Future<void> markProfileCompleted() async {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception("User not logged in");

    await safeApi(
      () => _client
          .from("profiles")
          .update({
            "is_profile_completed": true,
            "onboarding_step": 4,
            "updated_at": DateTime.now().toIso8601String(),
          })
          .eq("id", user.id),
    );
    await _registerPushTokenIfNeeded();
  }
}
