import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cuk_commit/core/utils/network_safe.dart';
import '../models/app_update.dart';

class UpdatesRepository {
  final SupabaseClient _client = Supabase.instance.client;

  /// Fetch all updates for the current user
  Future<List<AppUpdate>> getUpdates() async {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception("Not logged in");

    final res = await safeApi(
      () => _client
          .from('updates')
          .select('*')
          .order('created_at', ascending: false),
    );

    if (res == null) return [];

    return (res as List).map<AppUpdate>((e) => AppUpdate.fromMap(e)).toList();
  }

  /// Mark a specific update as read
  Future<void> markUpdateAsRead(String updateId) async {

    // print("Update Id: $updateId");
    final user = _client.auth.currentUser;
    if (user == null) return;

    await safeApi(
      () => _client.from('update_reads').upsert({
        'user_id': user.id,
        'update_id': updateId,
        'read_at': DateTime.now().toIso8601String(),
      }),
    );
  }

  /// Get list of update IDs that the user has read
  Future<Set<String>> getReadUpdateIds() async {
    final user = _client.auth.currentUser;
    if (user == null) return {};

    final res = await safeApi(
      () => _client
          .from('update_reads')
          .select('update_id')
          .eq('user_id', user.id),
    );

    if (res == null) return {};

    return (res as List)
        .map<String>((e) => e['update_id']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toSet();
  }

  /// Subscribe to realtime updates
  /// Returns a RealtimeChannel that should be removed when done
  RealtimeChannel subscribeToUpdates(void Function(AppUpdate) onNewUpdate) {
    final channel = _client
        .channel('updates_channel')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'updates',
          callback: (payload) {
            final newData = payload.newRecord;
            final update = AppUpdate.fromMap(newData);
            onNewUpdate(update);
          },
        )
        .subscribe();

    return channel;
  }

  /// Unsubscribe from realtime updates
  Future<void> unsubscribeFromUpdates(RealtimeChannel channel) async {
    await _client.removeChannel(channel);
  }
}
