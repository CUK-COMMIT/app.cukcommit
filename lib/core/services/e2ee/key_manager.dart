import 'dart:convert';

import 'package:cuk_commit/core/services/e2ee/key_api.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:libsignal_protocol_dart/libsignal_protocol_dart.dart';
class KeyService {
  final storage = FlutterSecureStorage();

  Future<void> init(String userId) async {
    if (await storage.read(key: 'identityKey') != null) return;

    final identity = generateIdentityKeyPair();
    final regId = generateRegistrationId(false);

    final signedPreKey = generateSignedPreKey(identity, 1);
    final preKeys = generatePreKeys(0, 50);

    await storage.write(
        key: 'identityKey', value: base64Encode(identity.serialize()));
    await storage.write(key: 'regId', value: regId.toString());
    await storage.write(
        key: 'signedPreKey', value: base64Encode(signedPreKey.serialize()));

    for (var k in preKeys) {
      await storage.write(
          key: 'prekey_${k.id}', value: base64Encode(k.serialize()));
    }

    await uploadPublicBundle(userId, identity, signedPreKey, preKeys);
  }
}
