import 'dart:convert';
import 'dart:typed_data';

import 'package:libsignal_protocol_dart/libsignal_protocol_dart.dart';

import 'signal_context.dart';

Future<Map<String, dynamic>> encrypt(String peerId, String text) async {
  final stores = SignalContext.instance.stores;

  final address = SignalProtocolAddress(peerId, 1);

  final cipher = SessionCipher(
    stores.sessionStore,
    stores.preKeyStore,
    stores.signedPreKeyStore,
    stores.identityStore,
    address,
  );

  final msg = await cipher.encrypt(
      Uint8List.fromList(utf8.encode(text)));

  return {
    "ciphertext": base64Encode(msg.serialize()),
    "message_crypt_type": msg.getType(),
  };
}
