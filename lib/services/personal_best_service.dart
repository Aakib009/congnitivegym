import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/daily_workout.dart';
import 'auth_service.dart';

/// Tracks persistent personal records, cleared scenes/challenges, best combos,
/// and Blitz high scores across all cognitive training modules per user.
class PersonalBestService extends ChangeNotifier {
  PersonalBestService._();

  static final PersonalBestService instance = PersonalBestService._();
  static const String _storageKeyBase = 'cognitive_personal_bests';

  Map<String, GamePersonalBest> _records = {};
  String? _loadedForUserId;
  bool _initialized = false;

  String get _effectiveUserId {
    final uid = AuthService.instance.currentUser?.id;
    return (uid != null && uid.isNotEmpty) ? uid : 'guest';
  }

  String _storageKey(String userId) => '${_storageKeyBase}_$userId';

  /// Loads personal best records for the currently active account or guest.
  Future<void> init({String? userId}) async {
    final targetUser = (userId != null && userId.isNotEmpty)
        ? userId
        : _effectiveUserId;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey(targetUser)) ?? '';
      _records = GamePersonalBest.decodeMap(raw);
    } catch (_) {
      _records = {};
    }
    _loadedForUserId = targetUser;
    _initialized = true;
    notifyListeners();
  }

  /// Ensures cache reflects the active user if user switched accounts.
  Future<void> _ensureLoaded() async {
    final active = _effectiveUserId;
    if (!_initialized || _loadedForUserId != active) {
      await init(userId: active);
    }
  }

  /// Synchronous lookup of a game's personal best record.
  GamePersonalBest getRecord(String exerciseType) {
    return _records[exerciseType] ?? GamePersonalBest.empty(exerciseType);
  }

  /// Synchronous lookup for all tracked game records.
  Map<String, GamePersonalBest> get allRecords => Map.unmodifiable(_records);

  /// Clears in-memory personal records when switching accounts or logging out.
  void resetOnLogout() {
    _records = {};
    _loadedForUserId = null;
    _initialized = false;
    notifyListeners();
  }

  /// Records a completed exercise run and returns which records (if any) were broken.
  Future<PersonalBestDiff> recordOutcome({
    required String exerciseType,
    required double score,
    double? accuracy,
    int combo = 0,
    int? durationSeconds,
    int? blitzScore,
    String? clearedSubId,
  }) async {
    await _ensureLoaded();

    final prev = getRecord(exerciseType);
    final hadPriorRuns = prev.playCount > 0;

    final clampedScore = score.clamp(0.0, 100.0);
    final clampedAcc = accuracy?.clamp(0.0, 100.0);

    final isNewBestScore = hadPriorRuns && clampedScore > prev.bestScore;
    final isNewBestAccuracy = hadPriorRuns &&
        clampedAcc != null &&
        clampedAcc > prev.bestAccuracy;
    final isNewBestCombo = hadPriorRuns && combo > 0 && combo > prev.bestCombo;
    final isNewFastestTime = hadPriorRuns &&
        durationSeconds != null &&
        durationSeconds > 0 &&
        (prev.fastestSeconds == null || durationSeconds < prev.fastestSeconds!);
    final isNewBlitzRecord =
        blitzScore != null && blitzScore > 0 && blitzScore > prev.bestBlitzScore;

    final nextSubIds = List<String>.from(prev.clearedSubIds);
    if (clearedSubId != null &&
        clearedSubId.isNotEmpty &&
        !nextSubIds.contains(clearedSubId)) {
      nextSubIds.add(clearedSubId);
    }

    int? nextFastest = prev.fastestSeconds;
    if (durationSeconds != null && durationSeconds > 0) {
      nextFastest = nextFastest == null
          ? durationSeconds
          : min(nextFastest, durationSeconds);
    }

    final updated = prev.copyWith(
      bestScore: max(prev.bestScore, clampedScore),
      bestAccuracy:
          clampedAcc != null ? max(prev.bestAccuracy, clampedAcc) : prev.bestAccuracy,
      bestCombo: max(prev.bestCombo, combo),
      fastestSeconds: nextFastest,
      bestBlitzScore:
          blitzScore != null ? max(prev.bestBlitzScore, blitzScore) : prev.bestBlitzScore,
      playCount: prev.playCount + 1,
      clearedSubIds: nextSubIds,
      lastPlayedAt: DateTime.now(),
    );

    _records[exerciseType] = updated;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey(_effectiveUserId),
        GamePersonalBest.encodeMap(_records),
      );
    } catch (_) {}

    return PersonalBestDiff(
      isNewBestScore: isNewBestScore,
      isNewBestAccuracy: isNewBestAccuracy,
      isNewBestCombo: isNewBestCombo,
      isNewFastestTime: isNewFastestTime,
      isNewBlitzRecord: isNewBlitzRecord,
      previousBestScore: prev.bestScore,
      current: updated,
    );
  }
}
