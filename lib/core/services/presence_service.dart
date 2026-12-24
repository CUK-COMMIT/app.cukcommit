import 'package:supabase_flutter/supabase_flutter.dart';

class PresenceService {
  final SupabaseClient _supabase = Supabase.instance.client;
  RealtimeChannel? _channel;
  

  Future<void> start({
    required void Function(Set<String> onlineUserIds) onSync,
  }) async {
    await _channel?.unsubscribe();
    final userId = _supabase.auth.currentUser!.id;

    _channel = _supabase.channel('online-users');

    _channel!
      ..onPresenceSync((_) {
        final List<SinglePresenceState> states = _channel!.presenceState();

        final onlineUserIds = <String>{};

        for (final state in states) {
          final payload = state.presences.first.payload;
          final uid = payload['user_id'];
          if (uid != null) {
            onlineUserIds.add(uid);
          }
        }

        onSync(onlineUserIds);
      })
      ..subscribe((status, _) async {
        if (status == RealtimeSubscribeStatus.subscribed) {
          await _channel!.track({
            "user_id": userId,
            "online_at": DateTime.now().toIso8601String(),
          });
        }
      });
  }

  Future<void> stop() async {
    await _channel?.untrack();
    await _channel?.unsubscribe();
  }
}
