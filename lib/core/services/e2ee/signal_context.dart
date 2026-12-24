import 'package:libsignal_protocol_dart/libsignal_protocol_dart.dart';

import 'signal_store.dart';

class SignalContext {
  static final SignalContext instance = SignalContext._();

  late SignalStores stores;
  late IdentityKeyPair identityKeyPair;
  late int registrationId;

  SignalContext._();
}
