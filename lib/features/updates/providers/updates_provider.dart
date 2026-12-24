import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/app_update.dart';
import '../repositories/updates_repository.dart';

class UpdatesProvider extends ChangeNotifier {
  final UpdatesRepository _repository;

  List<AppUpdate> _updates = [];
  Set<String> _readUpdateIds = {};
  bool _isLoading = false;
  String? _error;
  RealtimeChannel? _realtimeChannel;

  UpdatesProvider({required UpdatesRepository repository})
    : _repository = repository {
    _initialize();
  }

  List<AppUpdate> get updates => _updates;
  bool get isLoading => _isLoading;
  String? get error => _error;

  /// Get count of unread updates
  int get unreadCount =>
      _updates.where((update) => !_readUpdateIds.contains(update.id)).length;

  /// Get only unread updates
  List<AppUpdate> get unreadUpdates =>
      _updates.where((update) => !_readUpdateIds.contains(update.id)).toList();

  /// Check if a specific update has been read
  bool isUpdateRead(String updateId) => _readUpdateIds.contains(updateId);

  /// Initialize: fetch updates and read status, then subscribe to realtime
  Future<void> _initialize() async {
    await fetchUpdates();
    _subscribeToRealtime();
  }

  /// Fetch all updates from the database
  Future<void> fetchUpdates() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      // Fetch updates and read status in parallel
      final results = await Future.wait([
        _repository.getUpdates(),
        _repository.getReadUpdateIds(),
      ]);

      _updates = results[0] as List<AppUpdate>;
      _readUpdateIds = results[1] as Set<String>;
    } catch (e) {
      _error = e.toString();
    }

    _isLoading = false;
    notifyListeners();
  }

  /// Mark an update as read
  Future<void> markAsRead(String updateId) async {
    if (_readUpdateIds.contains(updateId)) return;

    try {
      await _repository.markUpdateAsRead(updateId);
      _readUpdateIds.add(updateId);
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    }
  }

  /// Mark all updates as read
  Future<void> markAllAsRead() async {
    try {
      final unreadIds = _updates
          .where((update) => !_readUpdateIds.contains(update.id))
          .map((update) => update.id)
          .toList();

      // Mark all as read in parallel
      await Future.wait(
        unreadIds.map((id) => _repository.markUpdateAsRead(id)),
      );

      _readUpdateIds.addAll(unreadIds);
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    }
  }

  /// Subscribe to realtime updates
  void _subscribeToRealtime() {
    _realtimeChannel = _repository.subscribeToUpdates((newUpdate) {
      // Add new update to the beginning of the list
      _updates.insert(0, newUpdate);
      notifyListeners();
    });
  }

  /// Unsubscribe from realtime updates
  Future<void> _unsubscribeFromRealtime() async {
    if (_realtimeChannel != null) {
      await _repository.unsubscribeFromUpdates(_realtimeChannel!);
      _realtimeChannel = null;
    }
  }

  /// Clear error message
  void clearError() {
    _error = null;
    notifyListeners();
  }

  /// Clear all data (called on logout)
  void clear() {
    _updates = [];
    _readUpdateIds = {};
    _isLoading = false;
    _error = null;
    _unsubscribeFromRealtime();
    notifyListeners();
  }

  @override
  void dispose() {
    _unsubscribeFromRealtime();
    super.dispose();
  }
}
