import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:cuk_commit/core/services/supabase_storage_service.dart';
import 'package:cuk_commit/features/onboarding/repositories/onboarding_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class OnboardingProvider extends ChangeNotifier {
  final OnboardingRepository _repository;

  OnboardingProvider({required OnboardingRepository repository})
    : _repository = repository;

  static const int maxPhotos = 6;

  // ============================
  // User data
  // ============================
  String _name = '';
  DateTime? _birthDate;

  String _gender = '';
  String _relationshipGoal = '';
  String _matchPreference = '';

  final List<String> _interests = [];

  // ============================
  // Student Verification
  // ============================
  String _rollNo = '';
  String _department = '';
  String _year = '';
  String _program = '';

  String? _studentIdPhotoUrl;

  final List<String?> _photoSlots = List<String?>.filled(maxPhotos, null);

  // ============================
  // Upload state
  // ============================
  bool _isUploading = false;
  int _uploadingIndex = -1;

  bool get isUploading => _isUploading;
  int get uploadingIndex => _uploadingIndex;

  void _setUploading(bool value, {int index = -1}) {
    _isUploading = value;
    _uploadingIndex = value ? index : -1;
    notifyListeners();
  }

  // ============================
  // Getters
  // ============================
  String get name => _name;
  DateTime? get birthDate => _birthDate;

  String get gender => _gender;
  String get relationshipGoal => _relationshipGoal;
  String get matchPreference => _matchPreference;

  List<String> get interests => List.unmodifiable(_interests);
  List<String?> get photoSlots => List.unmodifiable(_photoSlots);

  List<String> get photos => _photoSlots.whereType<String>().toList();

  int get uploadedCount => photos.length;
  bool get hasMinPhotos => uploadedCount >= 2;

  String get rollNo => _rollNo;
  String get department => _department;
  String get year => _year;
  String get program => _program;
  String? get studentIdPhotoUrl => _studentIdPhotoUrl;

  bool get isProfileFormValid =>
      _gender.isNotEmpty &&
      _relationshipGoal.isNotEmpty &&
      _matchPreference.isNotEmpty;

  bool get isInterestsValid => _interests.isNotEmpty;

  bool get isStudentVerificationValid =>
      _rollNo.isNotEmpty &&
      _department.isNotEmpty &&
      _year.isNotEmpty &&
      _program.isNotEmpty &&
      (_studentIdPhotoUrl ?? '').isNotEmpty;

  // ============================
  // Setters (NORMALIZED)
  // ============================
  void updateName(String value) {
    _name = value;
    notifyListeners();
  }

  void updateBirthDate(DateTime? value) {
    _birthDate = value;
    notifyListeners();
  }

  void updateGender(String value) {
    _gender = value.trim();
    notifyListeners();
  }

  void updateRelationshipGoal(String value) {
    _relationshipGoal = value.trim().isEmpty ? "Not Sure" : value.trim();
    notifyListeners();
  }

  void updateMatchPreference(String value) {
    _matchPreference = value.trim().isEmpty ? "Both" : value.trim();
    notifyListeners();
  }

  void toggleInterest(String interest) {
    final clean = interest.trim();

    if (_interests.contains(clean)) {
      _interests.remove(clean);
    } else {
      _interests.add(clean);
    }
    notifyListeners();
  }

  Future<void> loadInterestsFromDb() async {
    try {
      final interests = await _repository.getMyInterests();
      _interests.clear();
      _interests.addAll(interests);
      notifyListeners();
    } catch (e) {
      // debugPrint("Failed to load interests: $e");
    }
  }

  void setRollNo(String value) {
    _rollNo = value.trim();
    notifyListeners();
  }

  void updateDepartment(String value) {
    _department = value.trim();
    notifyListeners();
  }

  void updateYear(String value) {
    _year = value.trim();
    notifyListeners();
  }

  void updateProgram(String value) {
    _program = value.trim();
    notifyListeners();
  }

  // ============================
  bool _isValidSlot(int i) => i >= 0 && i < maxPhotos;

  void setPhotoSlot(int slotIndex, String? url) {
    if (!_isValidSlot(slotIndex)) return;
    _photoSlots[slotIndex] = url;
    notifyListeners();
  }

  // ============================
  Future<void> loadMyPhotosFromDb() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;

    final rows = await _repository.getMyPhotos();

    for (int i = 0; i < _photoSlots.length; i++) {
      _photoSlots[i] = null;
    }

    for (final row in rows) {
      final slotIndex = row["slot_index"] as int;
      final url = row["url"] as String;
      if (_isValidSlot(slotIndex)) {
        _photoSlots[slotIndex] = url; // Store path from DB
      }
    }

    notifyListeners();
  }

  // ============================
  Future<String> uploadPhotoToSupabase({
    required File file,
    required int slotIndex,
  }) async {
    if (!_isValidSlot(slotIndex)) {
      throw Exception("Invalid photo slot index: $slotIndex");
    }

    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) throw Exception("User not logged in");

    _setUploading(true, index: slotIndex);

    try {
      // Delete old file from storage if it exists
      final oldPath = _photoSlots[slotIndex];
      if (oldPath != null) {
        try {
          await SupabaseStorageService.deleteByPath(oldPath);
        } catch (e) {
          // Ignore deletion errors (file might not exist)
        }
      }

      // Upload new file
      final path = await SupabaseStorageService.uploadUserPhoto(
        file: file,
        uid: user.id,
        slotIndex: slotIndex,
      );

      try {
        await _repository.upsertPhotoSlot(
          slotIndex: slotIndex,
          url: path, // STORE PATH
          isPrimary: slotIndex == 0,
        );
      } catch (dbError) {
        // Handle Duplicate ID (conflict)
        if (dbError.toString().toLowerCase().contains("duplicate") ||
            dbError.toString().contains("23505")) {
          // Delete previous and retry
          try {
            await _repository.deletePhotoSlot(slotIndex: slotIndex);
            await _repository.upsertPhotoSlot(
              slotIndex: slotIndex,
              url: path,
              isPrimary: slotIndex == 0,
            );
          } catch (retryError) {
            _handleNetworkError(retryError);
          }
        } else {
          _handleNetworkError(dbError);
        }
      }

      _photoSlots[slotIndex] = path;

      notifyListeners();

      return path;
    } catch (e) {
      _handleNetworkError(e);
      rethrow; // _handleNetworkError throws, so this is just for analyzer
    } finally {
      _setUploading(false);
    }
  }

  void _handleNetworkError(dynamic e) {
    final s = e.toString();
    if (s.contains("SocketException") ||
        s.contains("Network") ||
        s.contains("ClientException") ||
        s.contains("Exception")) {
      // Broad catch as per previous user pattern
      throw Exception("No internet connection try again later");
    }
    throw e;
  }

  Future<void> removePhotoAt(int slotIndex) async {
    if (!_isValidSlot(slotIndex)) return;

    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;

    final path = _photoSlots[slotIndex];
    if (path == null) return;

    _photoSlots[slotIndex] = null;
    notifyListeners();

    try {
      // Delete from DB first
      await _repository.deletePhotoSlot(slotIndex: slotIndex);

      // Delete from storage using exact path
      await SupabaseStorageService.deleteByPath(path);
    } catch (e) {
      // debugPrint("Remove photo failed: $e");
    }
  }

  // ============================
  Future<String> uploadStudentIdPhoto({required File file}) async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) throw Exception("User not logged in");

    _setUploading(true, index: 999);

    try {
      final path = await SupabaseStorageService.uploadStudentId(
        file: file,
        uid: user.id,
      );

      _studentIdPhotoUrl = path; // STORE PATH
      notifyListeners();
      return path;
    } finally {
      _setUploading(false);
    }
  }

  // ============================
  Future<void> saveProfileSetupStep() async {
    if (!isProfileFormValid) throw Exception("Profile form incomplete");

    await _repository.saveUserProfileData(
      name: _name.trim(),
      gender: _gender,
      relationshipGoal: _relationshipGoal,
      matchPreference: _matchPreference,
    );
  }

  Future<void> completePhotoStep() async {
    if (!hasMinPhotos) throw Exception("Upload at least 2 photos");
    await _repository.completePhotoStep();
  }

  Future<void> completeInterestsStep() async {
    if (_interests.isEmpty) throw Exception("Select at least 1 interest");

    try {
      await _repository.saveInterests(_interests);
      await _repository.markInterestsCompleted();
      await generateUserEmbedding();
    } catch (e) {
      if (kDebugMode) debugPrint("Intrests error: $e");
      _handleNetworkError(e);
    }
  }

  Future<void> submitStudentVerification() async {
    if (!isStudentVerificationValid) {
      throw Exception("Student verification incomplete");
    }

    await _repository.saveStudentVerification(
      rollNo: _rollNo,
      department: _department,
      year: _year,
      program: _program,
      idPhotoUrl: _studentIdPhotoUrl!,
    );

    await _repository.markStudentVerificationSubmitted();
    await _repository.markProfileCompleted();
  }

  Future<void> generateUserEmbedding() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) throw Exception("User not logged in");

    final res = await Supabase.instance.client.functions.invoke(
      'generateEmbedding',
      body: {'user_id': user.id},
    );

    if (res.status != 200) {
      throw Exception("Embedding generation failed: ${res.data}");
    }
  }

  // ============================
  void reset() {
    _name = '';
    _birthDate = null;
    _gender = '';
    _relationshipGoal = '';
    _matchPreference = '';
    _interests.clear();

    _rollNo = '';
    _department = '';
    _year = '';
    _program = '';
    _studentIdPhotoUrl = null;

    for (int i = 0; i < _photoSlots.length; i++) {
      _photoSlots[i] = null;
    }

    _isUploading = false;
    _uploadingIndex = -1;

    notifyListeners();
  }
}
