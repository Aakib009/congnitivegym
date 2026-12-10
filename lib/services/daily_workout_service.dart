import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/game_catalog.dart';
import '../models/cognitive_analytics_model.dart';
import '../models/daily_workout.dart';
import '../models/rank_model.dart';
import '../models/user_profile.dart';
import 'achievement_service.dart';
import 'auth_service.dart';
import 'progress_service.dart';

/// Manages the adaptive 3-stage Daily Brain Circuit, calendar-day scoped
/// domain progress, claimable daily quests, Cognitive Index calculations,
/// and dynamic platform notifications.
class DailyWorkoutService extends ChangeNotifier {
  DailyWorkoutService._();

  static final DailyWorkoutService instance = DailyWorkoutService._();
  static const String _storageKeyBase = 'cognitive_daily_workout';
  static const int circuitBonusXp = 50;

  String _dateKey = _todayKey();
  String? _loadedUserId;
  bool _initialized = false;

  int _completedToday = 0;
  int _highPerformanceToday = 0;
  int _journalEntriesToday = 0;
  Set<String> _completedDomainsToday = {};
  Set<String> _completedGamesToday = {};
  Set<String> _claimedQuestsToday = {};
  bool _circuitBonusClaimed = false;

  int get completedToday => _completedToday;
  int get highPerformanceToday => _highPerformanceToday;
  int get journalEntriesToday => _journalEntriesToday;
  Set<String> get completedDomainsToday =>
      Set.unmodifiable(_completedDomainsToday);
  Set<String> get completedGamesToday => Set.unmodifiable(_completedGamesToday);
  bool get isCircuitBonusClaimed => _circuitBonusClaimed;

  static String _todayKey([DateTime? now]) {
    final dt = now ?? DateTime.now();
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }

  String get _effectiveUserId {
    final uid = AuthService.instance.currentUser?.id;
    return (uid != null && uid.isNotEmpty) ? uid : 'guest';
  }

  String _storageKey(String userId, String dateKey) =>
      '${_storageKeyBase}_${userId}_$dateKey';

  /// Initializes or rolls over daily state when the date or active account changes.
  Future<void> init({String? userId, DateTime? now}) async {
    final today = _todayKey(now);
    final activeUser = (userId != null && userId.isNotEmpty)
        ? userId
        : _effectiveUserId;

    _dateKey = today;
    _loadedUserId = activeUser;

    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey(activeUser, today));
      if (raw != null && raw.isNotEmpty) {
        final map = json.decode(raw) as Map<String, dynamic>;
        _completedToday = (map['completedToday'] as int?) ?? 0;
        _highPerformanceToday = (map['highPerformanceToday'] as int?) ?? 0;
        _journalEntriesToday = (map['journalEntriesToday'] as int?) ?? 0;
        _completedDomainsToday = Set<String>.from(
          (map['completedDomainsToday'] as List?) ?? const [],
        );
        _completedGamesToday = Set<String>.from(
          (map['completedGamesToday'] as List?) ?? const [],
        );
        _claimedQuestsToday = Set<String>.from(
          (map['claimedQuestsToday'] as List?) ?? const [],
        );
        _circuitBonusClaimed = (map['circuitBonusClaimed'] as bool?) ?? false;
      } else {
        _resetCounters();
      }
    } catch (_) {
      _resetCounters();
    }

    _initialized = true;
    notifyListeners();
  }

  void _resetCounters() {
    _completedToday = 0;
    _highPerformanceToday = 0;
    _journalEntriesToday = 0;
    _completedDomainsToday = {};
    _completedGamesToday = {};
    _claimedQuestsToday = {};
    _circuitBonusClaimed = false;
  }

  Future<void> _ensureFresh({DateTime? now}) async {
    final today = _todayKey(now);
    final activeUser = _effectiveUserId;
    if (!_initialized || _dateKey != today || _loadedUserId != activeUser) {
      await init(userId: activeUser, now: now);
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = json.encode({
        'completedToday': _completedToday,
        'highPerformanceToday': _highPerformanceToday,
        'journalEntriesToday': _journalEntriesToday,
        'completedDomainsToday': _completedDomainsToday.toList(),
        'completedGamesToday': _completedGamesToday.toList(),
        'claimedQuestsToday': _claimedQuestsToday.toList(),
        'circuitBonusClaimed': _circuitBonusClaimed,
      });
      await prefs.setString(_storageKey(_effectiveUserId, _dateKey), payload);
    } catch (_) {}
  }

  /// Clears in-memory state when a user logs out or switches accounts.
  void resetOnLogout() {
    _resetCounters();
    _loadedUserId = null;
    _initialized = false;
    notifyListeners();
  }

  /// Records a completed cognitive exercise against today's circuit & quests.
  Future<void> recordExerciseCompleted({
    required String exerciseType,
    double? performanceScore,
    DateTime? now,
  }) async {
    await _ensureFresh(now: now);

    _completedToday += 1;
    _completedGamesToday.add(exerciseType);

    final meta = GameCatalog.byExerciseType[exerciseType];
    if (meta != null) {
      _completedDomainsToday.add(meta.category.toUpperCase());
    }

    if (performanceScore != null && performanceScore >= 80.0) {
      _highPerformanceToday += 1;
    }

    await _persist();
    notifyListeners();
  }

  /// Records a journal reflection for daily mindfulness quest progress.
  Future<void> recordJournalEntry({DateTime? now}) async {
    await _ensureFresh(now: now);
    _journalEntriesToday += 1;
    await _persist();
    notifyListeners();
  }

  /// Formats the remaining time before local midnight reset.
  static String formatTimeUntilMidnight([DateTime? now]) {
    final current = now ?? DateTime.now();
    final nextMidnight = DateTime(current.year, current.month, current.day + 1);
    final diff = nextMidnight.difference(current);
    final hours = diff.inHours;
    final minutes = diff.inMinutes.remainder(60);
    return '${hours.toString().padLeft(2, '0')}h ${minutes.toString().padLeft(2, '0')}m';
  }

  /// Builds today's adaptive 3-stage Brain Circuit, mixing warm-up, weakest
  /// skill targeting, and executive synthesis without repeating modules.
  List<DailyCircuitStage> getDailyCircuit({
    CognitiveAnalyticsData? analytics,
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final daySeed = current.year * 10000 + current.month * 100 + current.day;

    // Stage 1: Fast perceptual or sequence warm-up
    const warmUpPool = [
      'sequence_master',
      'spot_the_difference',
      'observation_challenge',
    ];
    final warmUpType = warmUpPool[daySeed % warmUpPool.length];
    final warmUpMeta = GameCatalog.byExerciseType[warmUpType]!;

    // Stage 2: Target weakest cognitive skill from analytics when available
    final weakest = analytics?.weakestSkill ?? 'None';
    var targetMeta = weakest != 'None'
        ? GameCatalog.gameForSkill(weakest)
        : GameCatalog.byExerciseType[
            warmUpType == 'sequence_master'
                ? 'spot_the_difference'
                : 'sequence_master'
          ]!;

    if (targetMeta.exerciseType == warmUpMeta.exerciseType) {
      targetMeta = GameCatalog.allGames.firstWhere(
        (g) => g.exerciseType != warmUpMeta.exerciseType,
      );
    }

    // Stage 3: High-engagement synthesis / strategic finish
    const stage3Pool = ['scenario_lab', 'debate_arena', 'story_builder'];
    final rotatedStage3 = stage3Pool[(daySeed ~/ 2) % stage3Pool.length];
    var finishMeta = GameCatalog.byExerciseType[rotatedStage3]!;
    if (finishMeta.exerciseType == warmUpMeta.exerciseType ||
        finishMeta.exerciseType == targetMeta.exerciseType) {
      finishMeta = GameCatalog.allGames.firstWhere(
        (g) =>
            g.exerciseType != warmUpMeta.exerciseType &&
            g.exerciseType != targetMeta.exerciseType,
      );
    }

    final stage2Reason = weakest != 'None'
        ? 'Targets your growth area: $weakest'
        : 'Balances pattern and focus agility';

    return [
      DailyCircuitStage(
        stageNumber: 1,
        gameId: warmUpMeta.exerciseType,
        title: warmUpMeta.title,
        discipline: warmUpMeta.category,
        rationale: 'Neural warm-up & speed calibration',
        route: warmUpMeta.route,
        isCompleted: _completedGamesToday.contains(warmUpMeta.exerciseType),
      ),
      DailyCircuitStage(
        stageNumber: 2,
        gameId: targetMeta.exerciseType,
        title: targetMeta.title,
        discipline: targetMeta.category,
        rationale: stage2Reason,
        route: targetMeta.route,
        isCompleted: _completedGamesToday.contains(targetMeta.exerciseType),
      ),
      DailyCircuitStage(
        stageNumber: 3,
        gameId: finishMeta.exerciseType,
        title: finishMeta.title,
        discipline: finishMeta.category,
        rationale: 'Deep strategic synthesis finish',
        route: finishMeta.route,
        isCompleted: _completedGamesToday.contains(finishMeta.exerciseType),
      ),
    ];
  }

  /// Claims the idempotent +50 XP reward once all 3 circuit stages finish today.
  Future<int> claimCircuitBonus({
    CognitiveAnalyticsData? analytics,
    DateTime? now,
  }) async {
    await _ensureFresh(now: now);
    if (_circuitBonusClaimed) return 0;

    final stages = getDailyCircuit(analytics: analytics, now: now);
    final allDone = stages.every((s) => s.isCompleted);
    if (!allDone) return 0;

    final idKey = 'daily_circuit_${_effectiveUserId}_$_dateKey';
    await ProgressService.instance.recordCustomExerciseReward(
      xp: circuitBonusXp,
      exercisesCompleted: 0,
      idempotencyKey: idKey,
    );

    _circuitBonusClaimed = true;
    await _persist();
    notifyListeners();
    return circuitBonusXp;
  }

  /// Returns today's 3 actionable daily missions.
  List<DailyQuest> getDailyQuests() {
    return [
      DailyQuest(
        id: 'daily_pair',
        title: 'Double Session',
        description: 'Complete any 2 cognitive games today',
        targetRoute: '/games',
        currentProgress: _completedToday.clamp(0, 2),
        targetProgress: 2,
        xpReward: 20,
        isClaimed: _claimedQuestsToday.contains('daily_pair'),
      ),
      DailyQuest(
        id: 'precision_focus',
        title: 'High Precision',
        description: 'Score 80%+ on any cognitive exercise today',
        targetRoute: '/sequence-master',
        currentProgress: _highPerformanceToday.clamp(0, 1),
        targetProgress: 1,
        xpReward: 25,
        isClaimed: _claimedQuestsToday.contains('precision_focus'),
      ),
      DailyQuest(
        id: 'domain_explorer',
        title: 'Multi-Domain Workout',
        description: 'Train across 3 different disciplines today',
        targetRoute: '/games',
        currentProgress: _completedDomainsToday.length.clamp(0, 3),
        targetProgress: 3,
        xpReward: 30,
        isClaimed: _claimedQuestsToday.contains('domain_explorer'),
      ),
    ];
  }

  /// Claims an earned daily quest XP bonus with persistent idempotency.
  Future<int> claimQuestReward(String questId, {DateTime? now}) async {
    await _ensureFresh(now: now);
    if (_claimedQuestsToday.contains(questId)) return 0;

    final matching = getDailyQuests().where((q) => q.id == questId);
    if (matching.isEmpty) return 0;
    final quest = matching.first;
    if (!quest.isCompleted) return 0;

    final idKey = 'daily_quest_${_effectiveUserId}_${_dateKey}_$questId';
    await ProgressService.instance.recordCustomExerciseReward(
      xp: quest.xpReward,
      exercisesCompleted: 0,
      idempotencyKey: idKey,
    );

    _claimedQuestsToday.add(questId);
    await _persist();
    notifyListeners();
    return quest.xpReward;
  }

  /// Computes an objective 0–1000 in-app Cognitive Index summary derived solely
  /// from measured domain scores, streak consistency, and accuracy/score quality.
  static CognitiveRatingSummary computeCognitiveRating({
    required UserProfile user,
    required CognitiveAnalyticsData analytics,
  }) {
    if (user.totalExercisesCompleted == 0 &&
        analytics.totalExercisesCompleted == 0) {
      return CognitiveRatingSummary.empty();
    }

    // 1. Domain balance (0..100%)
    final double balancePct;
    if (!analytics.isEmpty) {
      final s = analytics.skillMetrics;
      final avgSkill =
          (s.criticalThinking +
              s.memory +
              s.observation +
              s.creativity +
              s.decisionMaking) /
          5.0;
      balancePct = avgSkill.clamp(0.0, 100.0);
    } else {
      final domainSum =
          user.creativityPoints.clamp(0, 150) +
          user.observationPoints.clamp(0, 150) +
          user.logicPoints.clamp(0, 150) +
          user.decisionMakingPoints.clamp(0, 150);
      balancePct = ((domainSum / 600.0) * 100.0).clamp(0.0, 100.0);
    }

    // 2. Quality & Accuracy (0..100%)
    final double qualityPct;
    if (!analytics.isEmpty && analytics.averageScore > 0) {
      qualityPct = (analytics.averageScore * 100.0).clamp(0.0, 100.0);
    } else {
      qualityPct = min(user.totalExercisesCompleted * 12.0, 75.0);
    }

    // 3. Consistency factor (streak up to 14 days + session maturity)
    final streakRatio = (user.currentStreak / 14.0).clamp(0.0, 1.0);
    final maturityRatio = (max(
              user.totalExercisesCompleted,
              analytics.totalExercisesCompleted,
            ) /
            20.0)
        .clamp(0.0, 1.0);
    final consistencyPct =
        ((streakRatio * 0.55 + maturityRatio * 0.45) * 100.0).clamp(0.0, 100.0);

    // Weighted total on 0..1000 index
    final rawRating =
        (balancePct * 4.5 + qualityPct * 3.5 + consistencyPct * 2.0).round();
    final rating = rawRating.clamp(0, 1000);

    final String tierLabel;
    if (rating >= 800) {
      tierLabel = 'Apex';
    } else if (rating >= 600) {
      tierLabel = 'Elite';
    } else if (rating >= 400) {
      tierLabel = 'Sharp';
    } else if (rating >= 200) {
      tierLabel = 'Tactical';
    } else {
      tierLabel = 'Initiate';
    }

    final targetGame = analytics.weakestSkill != 'None'
        ? GameCatalog.gameForSkill(analytics.weakestSkill)
        : GameCatalog.byExerciseType['sequence_master']!;

    final tip = analytics.weakestSkill != 'None'
        ? 'Boost ${analytics.weakestSkill} in ${targetGame.title} to elevate your Cognitive Index.'
        : analytics.performanceRecommendation;

    return CognitiveRatingSummary(
      rating: rating,
      tierLabel: tierLabel,
      domainBalancePercent: balancePct.round(),
      accuracyPercent: qualityPct.round(),
      consistencyPercent: consistencyPct.round(),
      recommendedGameId: targetGame.cardId,
      recommendedGameTitle: targetGame.title,
      recommendedRoute: targetGame.route,
      coachingTip: tip,
    );
  }

  /// Generates live, non-hardcoded notifications reflecting real player state.
  List<PlatformNotificationItem> buildNotifications({
    required UserProfile user,
    required CognitiveAnalyticsData analytics,
  }) {
    final items = <PlatformNotificationItem>[];

    // 1. Daily Circuit status
    final circuit = getDailyCircuit(analytics: analytics);
    final nextStage = circuit.where((s) => !s.isCompleted).toList();
    if (nextStage.isNotEmpty) {
      final s = nextStage.first;
      items.add(
        PlatformNotificationItem(
          id: 'notif_circuit_stage_${s.stageNumber}',
          title: 'Daily Circuit: Stage ${s.stageNumber} Ready',
          description: 'Play ${s.title} (${s.discipline}) — ${s.rationale}.',
          tag: '${3 - nextStage.length}/3 Done',
          actionRoute: s.route,
          isHighlight: true,
        ),
      );
    } else if (!_circuitBonusClaimed) {
      items.add(
        const PlatformNotificationItem(
          id: 'notif_circuit_claim',
          title: 'Daily Circuit Complete!',
          description: 'Claim your +$circuitBonusXp XP circuit bonus on Home.',
          tag: '+$circuitBonusXp XP Ready',
          isHighlight: true,
        ),
      );
    }

    // 2. Claimable quests alert
    final claimableQuests =
        getDailyQuests().where((q) => q.isCompleted && !q.isClaimed).toList();
    if (claimableQuests.isNotEmpty) {
      final totalBonus = claimableQuests.fold<int>(
        0,
        (sum, q) => sum + q.xpReward,
      );
      items.add(
        PlatformNotificationItem(
          id: 'notif_quests_claimable',
          title: '${claimableQuests.length} Daily Quest Reward(s) Ready',
          description:
              'Tap Claim on Home to collect +$totalBonus bonus XP.',
          tag: 'Bonus XP',
          isHighlight: true,
        ),
      );
    }

    // 3. Rank progression alert
    final rank = CognitiveRank.getRankForProfile(user);
    final nextRank = rank.nextRank;
    if (nextRank != null) {
      final xpNeeded = rank.getXpNeededForNext(user);
      items.add(
        PlatformNotificationItem(
          id: 'notif_rank_next',
          title: 'Next Tier: ${nextRank.name}',
          description: xpNeeded > 0
              ? 'Earn $xpNeeded more XP and meet mastery thresholds to unlock ${nextRank.title}.'
              : 'XP requirement met! Complete domain mastery drills to promote.',
          tag: 'Rank Arena',
          actionRoute: '/games',
        ),
      );
    }

    // 4. Achievement milestone snapshot
    final unlocked = user.unlockedAchievements.length;
    final totalAch = AchievementService.allAchievements.length;
    items.add(
      PlatformNotificationItem(
        id: 'notif_achievements',
        title: '$unlocked of $totalAch Achievements Unlocked',
        description:
            'Explore locked Sequence Master & Spot the Difference challenges for extra XP.',
        tag: 'Milestones',
        actionRoute: '/achievements',
      ),
    );

    return items;
  }
}
