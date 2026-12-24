import 'dart:convert';

import 'package:libsignal_protocol_dart/libsignal_protocol_dart.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> uploadPublicBundle(
  String userId,
  IdentityKeyPair identity,
  SignedPreKeyRecord signedPreKey,
  List<PreKeyRecord> preKeys,
) async {
  final supabase = Supabase.instance.client;

  await supabase.from('user_keys').upsert({
    'user_id': userId,
    'identity_key_pub':
        base64Encode(identity.getPublicKey().serialize()),
    'signed_prekey_pub':
        base64Encode(signedPreKey.getKeyPair().publicKey.serialize()),
    'signed_prekey_sig': base64Encode(signedPreKey.signature),
  });

  for (var pk in preKeys) {
    await supabase.from('one_time_prekeys').insert({
      'user_id': userId,
      'prekey_id': pk.id,
      'prekey_pub': base64Encode(pk.getKeyPair().publicKey.serialize()),
    });
  }
}
