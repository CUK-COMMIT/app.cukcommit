import 'package:flutter/foundation.dart';
import '../models/confession.dart';
import '../repositories/confession_repository.dart';

class ConfessionProvider extends ChangeNotifier {
  final ConfessionRepository _repo;

  ConfessionProvider({required ConfessionRepository repo}) : _repo = repo;

  List<Confession> _confessions = [];
  List<Confession> _myConfessions = [];
  
  bool _isLoading = false;
  bool _isLoadingMy = false;
  bool _isPosting = false;
  String? _error;
  
  bool _hasMore = true;
  bool _hasMoreMy = true;
  static const int _pageSize = 20;

  List<Confession> get confessions => _confessions;
  List<Confession> get myConfessions => _myConfessions;
  bool get isLoading => _isLoading;
  bool get isLoadingMy => _isLoadingMy;
  bool get isPosting => _isPosting;
  String? get error => _error;
  bool get hasMore => _hasMore;
  bool get hasMoreMy => _hasMoreMy;

  /// Load first page (or refresh).
  Future<void> loadConfessions({bool refresh = false}) async {
    if (_isLoading) return;
    if (refresh) {
      _confessions = [];
      _hasMore = true;
      _error = null;
    }
    if (!_hasMore) return;

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final items = await _repo.getConfessions(
        limit: _pageSize,
        offset: _confessions.length,
      );
      _confessions.addAll(items);
      if (items.length < _pageSize) _hasMore = false;
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Load my confessions.
  Future<void> loadMyConfessions({bool refresh = false}) async {
    if (_isLoadingMy) return;
    if (refresh) {
      _myConfessions = [];
      _hasMoreMy = true;
      _error = null;
    }
    if (!_hasMoreMy) return;

    _isLoadingMy = true;
    notifyListeners();

    try {
      final items = await _repo.getMyConfessions(
        limit: _pageSize,
        offset: _myConfessions.length,
      );
      _myConfessions.addAll(items);
      if (items.length < _pageSize) _hasMoreMy = false;
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoadingMy = false;
      notifyListeners();
    }
  }

  /// Post a new confession.
  Future<bool> postConfession({
    required String content,
    required bool isAnonymous,
  }) async {
    _isPosting = true;
    _error = null;
    notifyListeners();

    try {
      await _repo.postConfession(content: content, isAnonymous: isAnonymous);
      // Refresh both lists to include the new post.
      await loadConfessions(refresh: true);
      await loadMyConfessions(refresh: true);
      return true;
    } catch (e) {
      _error = e.toString();
      return false;
    } finally {
      _isPosting = false;
      notifyListeners();
    }
  }

  /// Toggle like — applies optimistic update.
  Future<void> toggleLike(String confessionId) async {
    int? i1 = _confessions.indexWhere((c) => c.id == confessionId);
    int? i2 = _myConfessions.indexWhere((c) => c.id == confessionId);
    if (i1 == -1) i1 = null;
    if (i2 == -1) i2 = null;

    if (i1 == null && i2 == null) return;
    final confession = i1 != null ? _confessions[i1] : _myConfessions[i2!];
    final wasLiked = confession.likedByMe;

    // Optimistic update
    if (i1 != null) {
      _confessions[i1] = _confessions[i1].copyWith(
        likedByMe: !wasLiked,
        likes: wasLiked ? confession.likes - 1 : confession.likes + 1,
      );
    }
    if (i2 != null) {
      _myConfessions[i2] = _myConfessions[i2].copyWith(
        likedByMe: !wasLiked,
        likes: wasLiked ? confession.likes - 1 : confession.likes + 1,
      );
    }
    notifyListeners();

    try {
      await _repo.toggleLike(confessionId, wasLiked);
    } catch (_) {
      // Revert on error
      if (i1 != null) _confessions[i1] = confession;
      if (i2 != null) _myConfessions[i2] = confession;
      notifyListeners();
    }
  }

  /// Delete own confession.
  Future<void> deleteConfession(String confessionId) async {
    try {
      await _repo.deleteConfession(confessionId);
      _confessions.removeWhere((c) => c.id == confessionId);
      _myConfessions.removeWhere((c) => c.id == confessionId);
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    }
  }
}
