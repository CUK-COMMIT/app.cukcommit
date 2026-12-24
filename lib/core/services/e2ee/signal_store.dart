import 'package:libsignal_protocol_dart/libsignal_protocol_dart.dart';

import 'signal_context.dart';

class SignalStores {
  late SessionStore sessionStore;
  late PreKeyStore preKeyStore;
  late SignedPreKeyStore signedPreKeyStore;
  late IdentityKeyStore identityStore;

  Future<void> init() async {
    final ctx = SignalContext.instance;

    sessionStore = InMemorySessionStore();
    preKeyStore = InMemoryPreKeyStore();
    signedPreKeyStore = InMemorySignedPreKeyStore();
    identityStore =
        InMemoryIdentityKeyStore(ctx.identityKeyPair, ctx.registrationId);

    ctx.stores = this;
  }
}
