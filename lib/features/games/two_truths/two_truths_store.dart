import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TwoTruthsSecret {
  final int lieIndex;
  final String salt;
  final bool revealedSent;

  const TwoTruthsSecret({
    required this.lieIndex,
    required this.salt,
    this.revealedSent = false,
  });

  Map<String, dynamic> toJson() => {
    'lieIndex': lieIndex,
    'salt': salt,
    'revealedSent': revealedSent,
  };

  factory TwoTruthsSecret.fromJson(Map<String, dynamic> json) =>
      TwoTruthsSecret(
        lieIndex: (json['lieIndex'] as num).toInt(),
        salt: json['salt'] as String,
        revealedSent: json['revealedSent'] == true,
      );
}

class TwoTruthsStore {
  TwoTruthsStore._();
  static const String _prefix = 'two_truths_secret_';

  static String computeHash(int lieIndex, String salt) {
    final bytes = utf8.encode('$lieIndex:$salt');
    return sha256.convert(bytes).toString();
  }

  static String generateSalt() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    return base64UrlEncode(bytes);
  }

  static Future<void> saveSecret(
    String inviteId,
    int lieIndex,
    String salt,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final secret = TwoTruthsSecret(lieIndex: lieIndex, salt: salt);
    await prefs.setString('$_prefix$inviteId', jsonEncode(secret.toJson()));
  }

  static Future<TwoTruthsSecret?> loadSecret(String inviteId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$_prefix$inviteId');
    if (raw == null || raw.isEmpty) return null;
    try {
      return TwoTruthsSecret.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> markRevealSent(String inviteId) async {
    final existing = await loadSecret(inviteId);
    if (existing == null || existing.revealedSent) return;
    final prefs = await SharedPreferences.getInstance();
    final updated = TwoTruthsSecret(
      lieIndex: existing.lieIndex,
      salt: existing.salt,
      revealedSent: true,
    );
    await prefs.setString('$_prefix$inviteId', jsonEncode(updated.toJson()));
  }
}
