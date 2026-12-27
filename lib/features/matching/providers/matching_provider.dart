import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cuk_commit/features/profile/providers/profile_provider.dart';
import '../models/exclusive_content.dart';
import '../models/match_criteria.dart';
import '../models/match_result.dart';
import '../repositories/matching_repository.dart';
// import '../models/badge.dart';

class MatchingProvider extends ChangeNotifier {
  final MatchingRepository _repo;
  ProfileProvider? _profileProvider;

  MatchingProvider({required MatchingRepository repo}) : _repo = repo {
    _init();
  }

  Future<void> _init() async {
    await _loadSavedCriteria();
    await loadDiscoverMatches();
    // await checkMatchOnlineStatus(currentMatch!.id);
    await _loadExclusiveContent();
  }

  // ---------------- STATE ----------------

  List<MatchResult> _matches = [];
  List<MatchResult> _discoverCache = [];
  List<MatchResult> _myMatches = [];
  List<ExclusiveContent> _exclusiveContent = [];

  MatchCriteria _criteria = const MatchCriteria();

  static const Duration _matchCooldownDuration = Duration(minutes: 20);

  bool _isLoading = false;
  bool _isLoadingContent = false;
  bool _cooldownActive = false;
  DateTime? _nextMatchesAt;

  int _currentMatchIndex = 0;
  String? _error;

  // ---------------- GETTERS ----------------

  bool get isLoading => _isLoading;
  bool get isLoadingContent => _isLoadingContent;
  bool get cooldownActive => _cooldownActive;
  DateTime? get nextMatchesAt => _nextMatchesAt;
  String? get error => _error;

  List<MatchResult> get matches => _matches;
  List<MatchResult> get myMatches => _myMatches;
  List<ExclusiveContent> get exclusiveContent => _exclusiveContent;

  MatchCriteria get criteria => _criteria;

  MatchResult? get currentMatch =>
      _matches.isNotEmpty && _currentMatchIndex < _matches.length
      ? _matches[_currentMatchIndex]
      : null;

  bool get hasMatches => _matches.isNotEmpty;

  bool get isPremiumUser => _profileProvider?.isPremium ?? false;

  int get monthsSubscribed => 0;

  bool get isIncognito => _criteria.isIncognitoMode;

  // ---------------- DISCOVER LOGIC ----------------

  Future<void> loadDiscoverMatches() async {
    _isLoading = true;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();

    final lastFetchMillis = prefs.getInt('discover_last_fetch');
    final cacheJson = prefs.getString('discover_cache');

    // COOLDOWN CHECK (1h) — only if cache exists
    // print('lastFetchMillis: $lastFetchMillis');
    if (lastFetchMillis != null) {
      final lastFetch = DateTime.fromMillisecondsSinceEpoch(
        lastFetchMillis,
      ).toLocal();
      if (now.difference(lastFetch).inMinutes >= 20 && cacheJson != null) {
        _cooldownActive = true;

        final decoded = jsonDecode(cacheJson);

        if (decoded is List &&
            decoded.isNotEmpty &&
            decoded.first is Map<String, dynamic>) {
          _discoverCache = decoded
              .map((e) => MatchResult.fromJson(Map<String, dynamic>.from(e)))
              .toList();
        } else {
          _discoverCache = [];
          await prefs.remove('discover_cache');
        }

        _matches = List.from(_discoverCache);
        _isLoading = false;
        notifyListeners();
        return;
      } else {
        try {
          final results = await _repo.getMatchesFromEngine();

          if (kDebugMode) debugPrint('(Matching Provider) Results: $results');
          if (results.isEmpty) {
            _cooldownActive = true;
            _matches = [];
            await _updateNextMatchesAt(prefs);
          } else {
            _cooldownActive = false;
            _nextMatchesAt = null;
            _discoverCache = results.take(20).toList();
            _matches = List.from(_discoverCache);

            await prefs.setInt(
              'discover_last_fetch',
              now.millisecondsSinceEpoch,
            );
            await prefs.setString(
              'discover_cache',
              jsonEncode(_discoverCache.map((e) => e.toJson()).toList()),
            );
          }
        } catch (e) {
          _error = e.toString();
          if (kDebugMode) debugPrint('(Matching Provider) Error: $_error');
        }
      }
    } else {
      try {
        final results = await _repo.getMatchesFromEngine();

        if (kDebugMode) debugPrint('(Matching Provider) Result: $results');
        if (results.isEmpty) {
          _cooldownActive = true;
          _matches = [];
          await _updateNextMatchesAt(prefs);
        } else {
          _cooldownActive = false;
          _nextMatchesAt = null;
          _discoverCache = results.take(20).toList();
          _matches = List.from(_discoverCache);

          await prefs.setInt('discover_last_fetch', now.millisecondsSinceEpoch);
          await prefs.setString(
            'discover_cache',
            jsonEncode(_discoverCache.map((e) => e.toJson()).toList()),
          );
        }
      } catch (e) {
        _error = e.toString();
        if (kDebugMode) debugPrint("Matching provider: $_error");
      }
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> _updateNextMatchesAt(SharedPreferences prefs) async {
    final fromServer = _repo.lastCooldownUntil;
    if (fromServer != null && fromServer.isAfter(DateTime.now())) {
      _nextMatchesAt = fromServer;
      return;
    }

    final dbLastFetch = await _repo.getLastMatchFetchTime();
    if (dbLastFetch != null) {
      final candidate = dbLastFetch.add(_matchCooldownDuration);
      if (candidate.isAfter(DateTime.now())) {
        _nextMatchesAt = candidate;
        return;
      }
    }

    final localMillis = prefs.getInt('discover_last_fetch');
    if (localMillis != null) {
      final candidate = DateTime.fromMillisecondsSinceEpoch(localMillis)
          .toLocal()
          .add(_matchCooldownDuration);
      if (candidate.isAfter(DateTime.now())) {
        _nextMatchesAt = candidate;
        return;
      }
    }

    _nextMatchesAt = null;
  }

  Future<void> _removeFromDiscoverCache(String id) async {
    final prefs = await SharedPreferences.getInstance();

    _discoverCache.removeWhere((m) => m.id == id);
    _matches = List.from(_discoverCache);

    await prefs.setString(
      'discover_cache',
      jsonEncode(_discoverCache.map((e) => e.toJson()).toList()),
    );

    if (_currentMatchIndex >= _matches.length) {
      _currentMatchIndex = _matches.isEmpty ? 0 : _matches.length - 1;
    }

    // AUTO REFILL WHEN CARDS FINISH
    if (_matches.isEmpty) {
      await loadDiscoverMatches();
      return;
    }

    notifyListeners();
  }

  Future<void> setIncognitoMode(bool value) async {
    _criteria = _criteria.copyWith(isIncognitoMode: value);
    notifyListeners();
  }

  // ---------------- MATCH ACTIONS ----------------

  Future<void> likeCurrent() async => _actOnCurrent(_repo.likeProfile);
  Future<void> dislikeCurrent() async => _actOnCurrent(_repo.dislikeProfile);
  Future<void> superLikeCurrent() async =>
      _actOnCurrent(_repo.superLikeProfile);

  Future<void> reportCurrent({String reason = "Reported"}) async {
    final m = currentMatch;
    if (m == null) return;
    await _repo.reportProfile(targetUserId: m.id, reason: reason);
    await _removeFromDiscoverCache(m.id);
  }

  Future<void> _actOnCurrent(
    Future<void> Function({required String targetUserId}) action,
  ) async {
    final m = currentMatch;
    if (m == null) return;
    await action(targetUserId: m.id);
    await _removeFromDiscoverCache(m.id);
  }

  Future<MatchResult> fetchProfileById(String id) async {
    final result = await _repo.getMatchById(id);
    if (result == null) {
      throw Exception("Profile not found");
    }
    return result;
  }

  void removeMatch(String id) {
    _repo.removeMatch(id);
  }

  List<ExclusiveContent> availableExclusiveContent() {
    final months = monthsSubscribed;
    return _exclusiveContent.where((c) => months >= c.requiredMonths).toList();
  }

  // ---------------- MY MATCHES ----------------

  Future<void> loadMyMatches() async {
    _myMatches = await _repo.getMyMatches();
    notifyListeners();
  }

  // ---------------- CRITERIA ----------------

  Future<void> _loadSavedCriteria() async {
    _criteria = await _repo.getMatchCriteria();
    notifyListeners();
  }

  // ---------------- EXCLUSIVE CONTENT ----------------

  Future<void> _loadExclusiveContent() async {
    _isLoadingContent = true;
    notifyListeners();
    _exclusiveContent = await _repo.getExclusiveContent();
    _isLoadingContent = false;
    notifyListeners();
  }

  // ---------------- NAVIGATION ----------------

  void nextMatch() {
    if (_currentMatchIndex < _matches.length - 1) {
      _currentMatchIndex++;
      notifyListeners();
    }
  }

  void previousMatch() {
    if (_currentMatchIndex > 0) {
      _currentMatchIndex--;
      notifyListeners();
    }
  }

  // ---------------- UTILS ----------------

  void clearError() {
    _error = null;
    notifyListeners();
  }

  /// Clear all matching data (called on logout)
  Future<void> clear() async {
    _matches = [];
    _discoverCache = [];
    _myMatches = [];
    _exclusiveContent = [];
    _criteria = const MatchCriteria();
    _isLoading = false;
    _isLoadingContent = false;
    _cooldownActive = false;
    _nextMatchesAt = null;
    _currentMatchIndex = 0;
    _error = null;

    // Clear SharedPreferences cache
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('discover_last_fetch');
    await prefs.remove('discover_cache');

    notifyListeners();
  }
}
