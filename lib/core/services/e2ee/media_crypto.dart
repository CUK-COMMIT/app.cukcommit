import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

final algorithm = AesGcm.with256bits();

Future<Map<String, dynamic>> encryptFile(Uint8List file) async {
  final secretKey = await algorithm.newSecretKey();
  final nonce = algorithm.newNonce();

  final box = await algorithm.encrypt(
    file,
    secretKey: secretKey,
    nonce: nonce,
  );

  return {
    "cipherFile": box.cipherText,
    "key": await secretKey.extractBytes(),
    "nonce": nonce,
  };
}
