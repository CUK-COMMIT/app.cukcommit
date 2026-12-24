import 'dart:convert';

import 'package:libsignal_protocol_dart/libsignal_protocol_dart.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<PreKeyBundle> fetchPreKeyBundle(String peerId) async {
  final supabase = Supabase.instance.client;

  final userKey = await supabase
      .from('user_keys')
      .select()
      .eq('user_id', peerId)
      .single();

  final preKey = await supabase
      .from('one_time_prekeys')
      .select()
      .eq('user_id', peerId)
      .limit(1)
      .single();

  return PreKeyBundle(
    1,
    int.parse(userKey['user_id']),
    preKey['prekey_id'],
    Curve.decodePoint(base64Decode(preKey['prekey_pub']), 0),
    1,
    Curve.decodePoint(base64Decode(userKey['signed_prekey_pub']), 0),
    base64Decode(userKey['signed_prekey_sig']),
    IdentityKey(Curve.decodePoint(
        base64Decode(userKey['identity_key_pub']), 0)),
  );
}
