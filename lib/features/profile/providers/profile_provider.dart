import 'package:flutter/material.dart';
import '../models/pofile_details.dart';
import '../models/profile_photo.dart';
import '../repositories/profile_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';


class ProfileProvider extends ChangeNotifier {
  final ProfileRepository _repository;

  ProfileDetails? _profile;
  List<ProfilePhoto>? _photos = [];
  bool _isLoading = false;
  String? _error;

  ProfileProvider({required ProfileRepository repository})
    : _repository = repository {
    _loadUserProfile();
  }

  ProfileDetails? get profileDetails => _profile;
  List<ProfilePhoto>? get userPhotos => _photos;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get isPremium => _profile?.isPremium ?? false;

  //load user profile
  Future<void> _loadUserProfile() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _profile = await _repository.getProfileDetails("current_user");
      _photos = await _repository.getUserPhotos("current_user");
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> updateProfileDetails(ProfileDetails details) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final oldProfile = _profile;

      await _repository.updateProfile(details);
      _profile = details;

      // Only regenerate if matching fields changed
      if (oldProfile != null &&
          (oldProfile.bio != details.bio ||
          oldProfile.program != details.program ||
          oldProfile.year != details.year ||
          oldProfile.relationshipGoal != details.relationshipGoal)) {
        await _regenerateEmbedding();
      }

    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }


  Future<void> _regenerateEmbedding() async {
  final user = Supabase.instance.client.auth.currentUser;
  if (user == null) return;

  try {
    final res = await Supabase.instance.client.functions.invoke(
      'generateEmbedding',
      body: {'user_id': user.id},
    );

    if (res.status != 200) {
      debugPrint("Embedding update failed: ${res.data}");
    }
  } catch (e) {
    debugPrint("Embedding exception: $e");
  }
}


  Future<void> updateProfilePhoto(List<ProfilePhoto> updatedPhotos) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      await _repository.updatePhotos(updatedPhotos);
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  //update preferences
  Future<void> updatePreferences(Map<String, dynamic> preferences) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      await _repository.updatePreferences(preferences);
      // Update local profile with new preferences
      if (_profile != null) {
        // Convert Map<String, dynamic> to Map<String, bool>
        final Map<String, bool> boolPreferences = {};
        preferences.forEach((key, value) {
          if (value is bool) {
            boolPreferences[key] = value;
          }
        });
        _profile = _profile!.copyWith(preferences: boolPreferences);
      }
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // upgrade to premium
  Future<void> upgradeToPremium() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      await _repository.upgardeToPremium();
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> getProfileDetails(String userId) async {
    _profile = await _repository.getProfileDetails(userId);
    notifyListeners();
  }

  Future<void> getUserPhotos(String userId) async {
    _photos = await _repository.getUserPhotos(userId);
    notifyListeners();
  }

  Future<void> refreshProfile() async {
    await _loadUserProfile();
    // notifyListeners();
  }
}
