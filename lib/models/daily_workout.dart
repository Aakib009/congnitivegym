import 'dart:convert';

/// Represents a single stage inside the adaptive 3-stage Daily Brain Circuit.
class DailyCircuitStage {
  final int stageNumber;
  final String gameId;
  final String title;
  final String discipline;
  final String rationale;
  final String route;
  final bool isCompleted;

  const DailyCircuitStage({
    required this.stageNumber,
    required this.gameId,
    required this.title,
    required this.discipline,
    required this.rationale,
    required this.route,
    this.isCompleted = false,
  });

  DailyCircuitStage copyWith({bool? isCompleted}) {
    return DailyCircuitStage(
      stageNumber: stageNumber,
      gameId: gameId,
      title: title,
      discipline: discipline,
      rationale: rationale,
      route: route,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }
}

/// Represents a daily mission with progress tracking and one-time XP bonus.
class DailyQuest {
  final String id;
  final String title;
  final String description;
  final String targetRoute;
  final int currentProgress;
  final int targetProgress;
  final int xpReward;
  final bool isClaimed;

  const DailyQuest({
    required this.id,
    required this.title,
    required this.description,
    required this.targetRoute,
    required this.currentProgress,
    required this.targetProgress,
    required this.xpReward,
    this.isClaimed = false,
  });

  bool get isCompleted => currentProgress >= targetProgress;

  double get progressRatio => targetProgress > 0
      ? (currentProgress / targetProgress).clamp(0.0, 1.0)
      : 0.0;
}

/// Objective in-app cognitive performance rating (0 to 1000) computed solely
/// from measured in-app scores, accuracy, domain balance, and training streak.
class CognitiveRatingSummary {
  final int rating;
  final String tierLabel;
  final int domainBalancePercent;
  final int accuracyPercent;
  final int consistencyPercent;
  final String recommendedGameId;
  final String recommendedGameTitle;
  final String recommendedRoute;
  final String coachingTip;

  const CognitiveRatingSummary({
    required this.rating,
    required this.tierLabel,
    required this.domainBalancePercent,
    required this.accuracyPercent,
    required this.consistencyPercent,
    required this.recommendedGameId,
    required this.recommendedGameTitle,
    required this.recommendedRoute,
    required this.coachingTip,
  });

  factory CognitiveRatingSummary.empty() {
    return const CognitiveRatingSummary(
      rating: 0,
      tierLabel: 'Unranked',
      domainBalancePercent: 0,
      accuracyPercent: 0,
      consistencyPercent: 0,
      recommendedGameId: 'SEQUENCE',
      recommendedGameTitle: 'Sequence Master',
      recommendedRoute: '/sequence-master',
      coachingTip:
          'Complete your first training round to establish your baseline Cognitive Index.',
    );
  }
}

/// Dynamic activity alert surfaced in the platform notifications center.
class PlatformNotificationItem {
  final String id;
  final String title;
  final String description;
  final String tag;
  final String? actionRoute;
  final bool isHighlight;

  const PlatformNotificationItem({
    required this.id,
    required this.title,
    required this.description,
    required this.tag,
    this.actionRoute,
    this.isHighlight = false,
  });
}

/// Persistent per-game personal best record for a user.
class GamePersonalBest {
  final String gameId;
  final double bestScore;
  final double bestAccuracy;
  final int bestCombo;
  final int? fastestSeconds;
  final int bestBlitzScore;
  final int playCount;
  final List<String> clearedSubIds;
  final DateTime? lastPlayedAt;

  const GamePersonalBest({
    required this.gameId,
    this.bestScore = 0.0,
    this.bestAccuracy = 0.0,
    this.bestCombo = 0,
    this.fastestSeconds,
    this.bestBlitzScore = 0,
    this.playCount = 0,
    this.clearedSubIds = const [],
    this.lastPlayedAt,
  });

  factory GamePersonalBest.empty(String gameId) {
    return GamePersonalBest(gameId: gameId);
  }

  GamePersonalBest copyWith({
    double? bestScore,
    double? bestAccuracy,
    int? bestCombo,
    int? fastestSeconds,
    int? bestBlitzScore,
    int? playCount,
    List<String>? clearedSubIds,
    DateTime? lastPlayedAt,
  }) {
    return GamePersonalBest(
      gameId: gameId,
      bestScore: bestScore ?? this.bestScore,
      bestAccuracy: bestAccuracy ?? this.bestAccuracy,
      bestCombo: bestCombo ?? this.bestCombo,
      fastestSeconds: fastestSeconds ?? this.fastestSeconds,
      bestBlitzScore: bestBlitzScore ?? this.bestBlitzScore,
      playCount: playCount ?? this.playCount,
      clearedSubIds: clearedSubIds ?? this.clearedSubIds,
      lastPlayedAt: lastPlayedAt ?? this.lastPlayedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'gameId': gameId,
      'bestScore': bestScore,
      'bestAccuracy': bestAccuracy,
      'bestCombo': bestCombo,
      'fastestSeconds': fastestSeconds,
      'bestBlitzScore': bestBlitzScore,
      'playCount': playCount,
      'clearedSubIds': clearedSubIds,
      'lastPlayedAt': lastPlayedAt?.toIso8601String(),
    };
  }

  factory GamePersonalBest.fromJson(Map<String, dynamic> json) {
    return GamePersonalBest(
      gameId: (json['gameId'] as String?) ?? '',
      bestScore: (json['bestScore'] as num?)?.toDouble() ?? 0.0,
      bestAccuracy: (json['bestAccuracy'] as num?)?.toDouble() ?? 0.0,
      bestCombo: (json['bestCombo'] as int?) ?? 0,
      fastestSeconds: json['fastestSeconds'] as int?,
      bestBlitzScore: (json['bestBlitzScore'] as int?) ?? 0,
      playCount: (json['playCount'] as int?) ?? 0,
      clearedSubIds: List<String>.from((json['clearedSubIds'] as List?) ?? []),
      lastPlayedAt: json['lastPlayedAt'] != null
          ? DateTime.tryParse(json['lastPlayedAt'] as String)
          : null,
    );
  }

  static Map<String, GamePersonalBest> decodeMap(String raw) {
    if (raw.isEmpty) return {};
    try {
      final decoded = json.decode(raw) as Map<String, dynamic>;
      return decoded.map(
        (key, value) => MapEntry(
          key,
          GamePersonalBest.fromJson(value as Map<String, dynamic>),
        ),
      );
    } catch (_) {
      return {};
    }
  }

  static String encodeMap(Map<String, GamePersonalBest> map) {
    final raw = map.map((key, value) => MapEntry(key, value.toJson()));
    return json.encode(raw);
  }
}

/// Comparison delta returned after recording a completed run in PersonalBestService.
class PersonalBestDiff {
  final bool isNewBestScore;
  final bool isNewBestAccuracy;
  final bool isNewBestCombo;
  final bool isNewFastestTime;
  final bool isNewBlitzRecord;
  final double previousBestScore;
  final GamePersonalBest current;

  const PersonalBestDiff({
    this.isNewBestScore = false,
    this.isNewBestAccuracy = false,
    this.isNewBestCombo = false,
    this.isNewFastestTime = false,
    this.isNewBlitzRecord = false,
    this.previousBestScore = 0.0,
    required this.current,
  });

  bool get hasAnyRecord =>
      isNewBestScore ||
      isNewBestAccuracy ||
      isNewBestCombo ||
      isNewFastestTime ||
      isNewBlitzRecord;
}
