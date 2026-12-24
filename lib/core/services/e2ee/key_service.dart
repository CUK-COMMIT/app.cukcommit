import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:libsignal_protocol_dart/libsignal_protocol_dart.dart';

import 'key_api.dart';
import 'signal_context.dart';

Future<void> init(String userId) async {
  final ctx = SignalContext.instance;
  final storage = FlutterSecureStorage();

  if (await storage.read(key: 'identityKey') != null) return;

  ctx.identityKeyPair = generateIdentityKeyPair();
  ctx.registrationId = generateRegistrationId(false);

  final signedPreKey = generateSignedPreKey(ctx.identityKeyPair, 1);
  final preKeys = generatePreKeys(0, 50);

  await storage.write(
      key: 'identityKey',
      value: base64Encode(ctx.identityKeyPair.serialize()));
  await storage.write(
      key: 'regId', value: ctx.registrationId.toString());
  await storage.write(
      key: 'signedPreKey',
      value: base64Encode(signedPreKey.serialize()));

  await uploadPublicBundle(userId, ctx.identityKeyPair, signedPreKey, preKeys);
}
