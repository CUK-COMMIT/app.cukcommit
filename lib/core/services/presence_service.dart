import 'package:supabase_flutter/supabase_flutter.dart';

class PresenceService {
  PresenceService._internal();
  static final PresenceService _instance = PresenceService._internal();
  factory PresenceService() => _instance;

  final SupabaseClient _supabase = Supabase.instance.client;
  RealtimeChannel? _channel;
  String? _activeUserId;
  void Function(Set<String> onlineUserIds)? _onSync;
  bool _isStarting = false;

  Future<void> start({
    required void Function(Set<String> onlineUserIds) onSync,
  }) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return;

    _onSync = onSync;

    // Avoid registering duplicate onPresenceSync listeners on the same channel,
    // which causes realtime_client's _transformState to run twice on the same
    // mutated presence map and throw on missing 'phx_ref'.
    if (_channel != null && _activeUserId == userId) return;
    if (_isStarting) return;
    _isStarting = true;

    try {
      await stop(clearCallback: false);

      _activeUserId = userId;
      final channel = _supabase.channel('online-users');
      _channel = channel;

      channel
        ..onPresenceSync((_) {
          final currentChannel = _channel;
          if (currentChannel == null) return;

          final List<SinglePresenceState> states = currentChannel
              .presenceState();
          final onlineUserIds = <String>{};

          for (final state in states) {
            if (state.presences.isEmpty) continue;
            final payload = state.presences.first.payload;
            final uid = payload['user_id'];
            if (uid is String) {
              onlineUserIds.add(uid);
            }
          }

          _onSync?.call(onlineUserIds);
        })
        ..subscribe((status, _) async {
          if (status == RealtimeSubscribeStatus.subscribed &&
              _channel == channel) {
            await channel.track({
              'user_id': userId,
              'online_at': DateTime.now().toIso8601String(),
            });
          }
        });
    } finally {
      _isStarting = false;
    }
  }

  Future<void> stop({bool clearCallback = true}) async {
    final channel = _channel;
    _channel = null;
    _activeUserId = null;
    if (clearCallback) {
      _onSync = null;
    }
    if (channel != null) {
      try {
        await channel.untrack();
      } catch (_) {}
      try {
        await _supabase.removeChannel(channel);
      } catch (_) {}
    }
  }
}
