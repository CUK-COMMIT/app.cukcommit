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
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    return "users/$uid/photos/slot_${slot}_$timestamp${_ext(file)}";
  }

  static String studentIdPath(String uid, File file) {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    return "users/$uid/student_verification/id_card_$timestamp${_ext(file)}";
  }

  // ================= UPLOAD =================

  /// Uploads and returns STORAGE PATH (not URL)
  static Future<String> uploadUserPhoto({
    required File file,
    required String uid,
    required int slotIndex,
  }) async {
    final path = slotPath(uid, slotIndex, file);

    await _client.storage
        .from(bucket)
        .upload(path, file, fileOptions: const FileOptions(upsert: false));

    return path; // IMPORTANT
  }

  static Future<String> uploadStudentId({
    required File file,
    required String uid,
  }) async {
    final path = studentIdPath(uid, file);

    await _client.storage
        .from(bucket)
        .upload(path, file, fileOptions: const FileOptions(upsert: false));

    return path;
  }

  /// Uploads a chat image or video under `users/$uid/chat_media/$roomId/...`
  /// so it works with existing user-scoped Storage RLS policies and returns
  /// its public URL.
  static Future<String> uploadChatMedia({
    required File file,
    required String uid,
    required String roomId,
  }) async {
    final ext = _ext(file);
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final path = "users/$uid/chat_media/$roomId/media_$timestamp$ext";

    await _client.storage
        .from(bucket)
        .upload(path, file, fileOptions: const FileOptions(upsert: false));

    return publicUrl(path);
  }

  // ================= URL BUILDER =================

  /// Convert DB path → public URL
  static String publicUrl(String path) {
    return _client.storage.from(bucket).getPublicUrl(path);
  }

  // ================= DELETE =================

  /// Delete file using exact path from database
  static Future<void> deleteByPath(String path) async {
    await _client.storage.from(bucket).remove([path]);
  }
}
