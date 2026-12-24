import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import '../models/pofile_details.dart';
import '../models/profile_photo.dart';
import '../repositories/profile_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ProfileProvider extends ChangeNotifier {
  final ProfileRepository _repository;
  StreamSubscription<AuthState>? _authSubscription;

  ProfileDetails? _profile;
  List<ProfilePhoto>? _photos = [];
  bool _isLoading = false;
  String? _error;

  ProfileProvider({required ProfileRepository repository})
    : _repository = repository {
    _authSubscription = Supabase.instance.client.auth.onAuthStateChange.listen((
      data,
    ) {
      final AuthChangeEvent event = data.event;
      if (event == AuthChangeEvent.signedIn ||
          event == AuthChangeEvent.initialSession) {
        if (data.session != null) {
          _loadUserProfile();
        }
      } else if (event == AuthChangeEvent.signedOut) {
        clear();
      }
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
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

    // debugPrint("Profile Provider: _loadUserProfile called");

    try {
      final user = Supabase.instance.client.auth.currentUser;
      // debugPrint("Profile Provider: user: $user");
      if (user == null) {
        // debugPrint("Profile Provider: No user logged in");
        throw Exception('No user logged in');
      }

      // 1. Optimistic Cache Load
      try {
        final cachedProfile = await _repository.getProfileFromCache(user.id);
        final cachedPhotos = await _repository.getPhotosFromCache(user.id);

        if (cachedProfile != null) {
          _profile = cachedProfile;
        }
        if (cachedPhotos.isNotEmpty) {
          _photos = cachedPhotos;
        }

        if (cachedProfile != null || cachedPhotos.isNotEmpty) {
          notifyListeners();
        }
      } catch (e) {
        // debugPrint('Profile Provider: Cache load error: $e');
      }

      // 2. Network Fetch (rebuilds cache)
      try {
        final freshProfile = await _repository.getProfileDetails(user.id);
        final freshPhotos = await _repository.getUserPhotos(user.id);

        _profile = freshProfile;
        _photos = freshPhotos;

        // Save fresh data to cache
        await _repository.saveProfileToCache(freshProfile);
        await _repository.savePhotosToCache(user.id, freshPhotos);
      } catch (networkError) {
        // debugPrint(
        //   'Profile Provider: Network error loading profile: $networkError',
        // );

        // Check if this is a "Profile not found" error (new user)
        if (networkError.toString().contains('Profile not found')) {
          // If we have no cached profile either, this is a new user
          if (_profile == null) {
            _error = 'Profile not set up yet. Student Id under verification.';
            // debugPrint("PROFILE MISSING FOR USER: ${user.id}");
            return;
          }
        }

        // If we have no profile (cache failed or empty) and network failed, set error
        if (_profile == null) {
          final errStr = networkError.toString();
          if (errStr.contains('SocketException') ||
              errStr.contains('ClientException')) {
            _error = 'No internet connection available';
            // debugPrint("Profile Provider: No internet connection available");
            return;
          }
          rethrow;
        }
        // If we have profile (from cache), keep showing it.
      }

      // debugPrint(
      //   "Profile Provider: _loadUserProfile _photos: ${_photos?.firstOrNull?.url}",
      // );
    } catch (e) {
      _error = e.toString();
      // debugPrint("Profile Provider: Error loading profile: $e");
    } finally {
      _isLoading = false;
      notifyListeners();
      // debugPrint("Profile Provider: _loadUserProfile finished");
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

      // Update cache on successful edit
      await _repository.saveProfileToCache(details);

      // Only regenerate if matching fields changed
      if (oldProfile != null &&
          (oldProfile.bio != details.bio ||
              oldProfile.program != details.program ||
              oldProfile.year != details.year ||
              oldProfile.relationshipGoal != details.relationshipGoal ||
              oldProfile.matchPreference != details.matchPreference)) {
        await _regenerateEmbedding();
      }
    } catch (e) {
      // Check for common network error patterns (SocketException, etc.) or just general catch
      if (e.toString().contains('SocketException') ||
          e.toString().contains('Network') ||
          e.toString().contains("Exception")) {
        _error = "No net connection try again later";
      } else {
        _error = e.toString();
      }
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
        // debugPrint("Embedding update failed: ${res.data}");
      }
    } catch (e) {
      // debugPrint("Embedding exception: $e");
    }
  }

  Future<bool> setPrimaryProfilePhoto(File file) async {
    _error = null;
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) return false;

      final updated = await _repository.setPrimaryProfilePhoto(file);
      _photos = updated;
      await _repository.savePhotosToCache(user.id, updated);
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('ProfileProvider.setPrimaryProfilePhoto error: $e');
      _error = 'Could not update profile photo. Please try again.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> removePrimaryProfilePhoto() async {
    _error = null;
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) return false;

      final updated = await _repository.removePrimaryProfilePhoto();
      _photos = updated;
      await _repository.savePhotosToCache(user.id, updated);
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('ProfileProvider.removePrimaryProfilePhoto error: $e');
      _error = 'Could not remove profile photo. Please try again.';
      notifyListeners();
      return false;
    }
  }

  Future<void> updateProfilePhoto(List<ProfilePhoto> updatedPhotos) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) throw Exception('No user logged in');

      await _repository.updatePhotos(updatedPhotos);

      _photos = updatedPhotos;
      // Update cache
      await _repository.savePhotosToCache(user.id, updatedPhotos);
    } catch (e) {
      if (e.toString().contains('SocketException') ||
          e.toString().contains('Network')) {
        _error = "No net connection try again later";
      } else {
        _error = e.toString();
      }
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

        // Save to cache
        await _repository.saveProfileToCache(_profile!);
      }
    } catch (e) {
      if (e.toString().contains('SocketException') ||
          e.toString().contains('Network')) {
        _error = "No net connection try again later";
      } else {
        _error = e.toString();
      }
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
      await _repository.upgradeToPremium();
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

  Future<void> updateLastSeen() async {
    await _repository.updateLastSeen();
  }

  /// Clear all profile data (called on logout)
  void clear() {
    _profile = null;
    _photos = [];
    _isLoading = false;
    _error = null;
    notifyListeners();
  }
}
