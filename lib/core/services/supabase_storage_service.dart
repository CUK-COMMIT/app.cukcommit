import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseStorageService {
  static const String bucket = "user_photo";
  static const int maxSlots = 6;

  static final SupabaseClient _client = Supabase.instance.client;

  // ================= PATH =================

  static String _ext(File f) {
    final e = p.extension(f.path).toLowerCase();
    if (e.isEmpty || e == ".jpeg" || e == ".heic") return ".jpg";
    return e;
  }

  static String slotPath(String uid, int slot, File file) {
    if (slot < 0 || slot >= maxSlots) {
      throw Exception("Invalid slot $slot");
    }
    return "users/$uid/photos/slot_$slot${_ext(file)}";
  }

  static String studentIdPath(String uid, File file) {
    return "users/$uid/student_verification/id_card${_ext(file)}";
  }

  // ================= UPLOAD =================

  /// Uploads and returns STORAGE PATH (not URL)
  static Future<String> uploadUserPhoto({
    required File file,
    required String uid,
    required int slotIndex,
  }) async {
    final path = slotPath(uid, slotIndex, file);

    await _client.storage.from(bucket).upload(
          path,
          file,
          fileOptions: const FileOptions(upsert: true),
        );

    return path; // IMPORTANT
  }

  static Future<String> uploadStudentId({
    required File file,
    required String uid,
  }) async {
    final path = studentIdPath(uid, file);

    await _client.storage.from(bucket).upload(
          path,
          file,
          fileOptions: const FileOptions(upsert: true),
        );

    return path;
  }

  // ================= URL BUILDER =================

  /// Convert DB path → public URL
  static String publicUrl(String path) {
    return _client.storage.from(bucket).getPublicUrl(path);
  }

  // ================= DELETE =================

  static Future<void> deleteSlot({
    required String uid,
    required int slotIndex,
  }) async {
    final base = "users/$uid/photos";
    await _client.storage.from(bucket).remove([
      "$base/slot_$slotIndex.jpg",
      "$base/slot_$slotIndex.png",
      "$base/slot_$slotIndex.webp",
    ]);
  }

  static Future<void> deleteStudentId(String uid) async {
    await _client.storage.from(bucket).remove([
      "users/$uid/student_verification/id_card.jpg",
      "users/$uid/student_verification/id_card.png",
      "users/$uid/student_verification/id_card.webp",
    ]);
  }
}
