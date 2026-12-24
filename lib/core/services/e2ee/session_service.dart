import 'package:cuk_commit/core/services/e2ee/signal_context.dart';
import 'package:libsignal_protocol_dart/libsignal_protocol_dart.dart';

import 'session_api.dart';

Future<void> createSession(String peerId) async {
  final bundle = await fetchPreKeyBundle(peerId);

  final address = SignalProtocolAddress(peerId, 1);

  final stores = SignalContext.instance.stores;

  final builder = SessionBuilder(
    stores.sessionStore,
    stores.preKeyStore,
    stores.signedPreKeyStore,
    stores.identityStore,
    address,
  );

  await builder.processPreKeyBundle(bundle);
}
