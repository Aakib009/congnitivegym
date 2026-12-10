import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/sequence_engine_models.dart';
import 'auth_service.dart';

/// Persists historical Sequence Master statistics, personal bests, and recent
/// sessions per signed-in user or guest using SharedPreferences.
class SequenceStatsService extends ChangeNotifier {
  SequenceStatsService._();

  static final SequenceStatsService instance = SequenceStatsService._();
  static const String _storageKeyBase = 'sequence_master_v2_stats';
  static const int _maxRecentSessions = 20;

  SequencePlayerStats _stats = const SequencePlayerStats();
  String? _loadedForUserId;
  String? _overrideUserId;
  bool _initialized = false;

  SequencePlayerStats get stats => _stats;

  String get _effectiveUserId {
    if (_overrideUserId != null && _overrideUserId!.isNotEmpty) {
      return _overrideUserId!;
    }
    final uid = AuthService.instance.currentUser?.id;
    return (uid != null && uid.isNotEmpty) ? uid : 'guest';
  }

  String _storageKey(String userId) => '${_storageKeyBase}_$userId';

  /// Loads historical statistics for the active user (or optional [userId] override).
  Future<void> init({String? userId}) async {
    _overrideUserId = (userId != null && userId.isNotEmpty) ? userId : null;
    final targetUser = _effectiveUserId;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey(targetUser)) ?? '';
      _stats = SequencePlayerStats.decode(raw);
    } catch (_) {
      _stats = const SequencePlayerStats();
    }
    _loadedForUserId = targetUser;
    _initialized = true;
    notifyListeners();
  }

  Future<void> _ensureLoaded() async {
    final active = _effectiveUserId;
    if (!_initialized || _loadedForUserId != active) {
      await init(userId: _overrideUserId);
    }
  }

  /// Clears in-memory cache when switching or logging out of accounts.
  void resetOnLogout() {
    _stats = const SequencePlayerStats();
    _loadedForUserId = null;
    _overrideUserId = null;
    _initialized = false;
    notifyListeners();
  }

  /// Records a completed Sequence Master session and persists aggregates.
  Future<bool> recordSession(SequenceSessionResult result) async {
    await _ensureLoaded();

    final isNewPersonalBest =
        result.totalScore > 0 && result.totalScore > _stats.bestScore;

    final existingMode = _stats.statsForMode(result.mode);
    final updatedMode = SequenceModeStats(
      mode: result.mode,
      sessionsPlayed: existingMode.sessionsPlayed + 1,
      bestScore: max(existingMode.bestScore, result.totalScore),
      highestSequence: max(
        existingMode.highestSequence,
        result.highestSequenceCompleted,
      ),
      totalRounds: existingMode.totalRounds + result.totalRounds,
      totalCorrectRounds:
          existingMode.totalCorrectRounds + result.correctAnswers,
    );

    final nextPerMode = Map<String, SequenceModeStats>.from(_stats.perMode)
      ..[result.mode.id] = updatedMode;

    final nextRecent = [result, ..._stats.recentSessions];
    if (nextRecent.length > _maxRecentSessions) {
      nextRecent.removeRange(_maxRecentSessions, nextRecent.length);
    }

    _stats = SequencePlayerStats(
      sessionsPlayed: _stats.sessionsPlayed + 1,
      bestScore: max(_stats.bestScore, result.totalScore),
      highestSequenceCompleted: max(
        _stats.highestSequenceCompleted,
        result.highestSequenceCompleted,
      ),
      totalRounds: _stats.totalRounds + result.totalRounds,
      totalCorrectRounds: _stats.totalCorrectRounds + result.correctAnswers,
      totalIncorrectRounds:
          _stats.totalIncorrectRounds + result.incorrectAnswers,
      totalResponseTimeMs:
          _stats.totalResponseTimeMs + result.averageResponseTimeMs,
      responseSampleCount: _stats.responseSampleCount + 1,
      bestStreak: max(_stats.bestStreak, result.bestStreak),
      perMode: Map.unmodifiable(nextPerMode),
      recentSessions: List.unmodifiable(nextRecent),
    );

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey(_effectiveUserId), _stats.encode());
    } catch (_) {}

    notifyListeners();
    return isNewPersonalBest;
  }

  /// Clears saved statistics for testing or explicit reset.
  Future<void> clearStats() async {
    _stats = const SequencePlayerStats();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_storageKey(_effectiveUserId));
    } catch (_) {}
    notifyListeners();
  }
}
