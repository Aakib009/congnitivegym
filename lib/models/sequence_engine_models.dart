import 'dart:convert';

import 'sequence_master.dart';

/// Five distinct memory & speed training modes in Sequence Master.
enum SequenceGameMode {
  colorSequence(
    id: 'color_sequence',
    title: 'Color Sequence',
    shortLabel: 'Colors',
    tagline: 'Remember vivid color patterns',
    description:
        'Watch the color tiles illuminate one by one, then repeat the exact sequence in order.',
    ruleSummary:
        'Tap tiles in forward order. Sequences lengthen after each hit.',
    tileCount: 6,
    isReverseOrder: false,
    hasSpeedPressure: false,
  ),
  numberRecall(
    id: 'number_recall',
    title: 'Number Recall',
    shortLabel: 'Numbers',
    tagline: 'Track escalating digit strings',
    description:
        'Memorize each flashed digit sequence on the 1-9 keypad and key it back accurately.',
    ruleSummary: 'Recall numeric sequences forward on the 3x3 digit pad.',
    tileCount: 9,
    isReverseOrder: false,
    hasSpeedPressure: false,
  ),
  shapeSequence(
    id: 'shape_sequence',
    title: 'Shape Sequence',
    shortLabel: 'Shapes',
    tagline: 'Encode distinct geometric forms',
    description:
        'Track geometric shape cues in exact presentation order without relying on color alone.',
    ruleSummary: 'Identify and tap geometric shape tiles in forward order.',
    tileCount: 6,
    isReverseOrder: false,
    hasSpeedPressure: false,
  ),
  reverseRecall(
    id: 'reverse_recall',
    title: 'Reverse Recall',
    shortLabel: 'Reverse',
    tagline: 'Flip working memory backwards',
    description:
        'Observe the full forward sequence, then enter every step strictly backwards from last to first.',
    ruleSummary:
        'Reproduce the sequence in reverse order (last item shown first).',
    tileCount: 6,
    isReverseOrder: true,
    hasSpeedPressure: false,
  ),
  speedChallenge(
    id: 'speed_challenge',
    title: 'Speed Challenge',
    shortLabel: 'Speed',
    tagline: 'Recall rapidly under strict timers',
    description:
        'High-tempo sequence playback with compressed viewing windows and rapid input countdowns.',
    ruleSummary: 'Fast playback and tight countdowns award extra speed bonus.',
    tileCount: 6,
    isReverseOrder: false,
    hasSpeedPressure: true,
  );

  final String id;
  final String title;
  final String shortLabel;
  final String tagline;
  final String description;
  final String ruleSummary;
  final int tileCount;
  final bool isReverseOrder;
  final bool hasSpeedPressure;

  const SequenceGameMode({
    required this.id,
    required this.title,
    required this.shortLabel,
    required this.tagline,
    required this.description,
    required this.ruleSummary,
    required this.tileCount,
    required this.isReverseOrder,
    required this.hasSpeedPressure,
  });

  static SequenceGameMode fromId(String id) {
    return SequenceGameMode.values.firstWhere(
      (m) => m.id == id,
      orElse: () => SequenceGameMode.colorSequence,
    );
  }
}

/// Four progressive difficulty tiers controlling sequence length, display timing,
/// input limits, and progression bounds.
enum SequenceGameDifficulty {
  easy(
    id: 'easy',
    label: 'Easy',
    subtitle: 'Longer display windows & 3-item start',
    startLength: 3,
    maxLength: 6,
    totalRounds: 5,
    displayDurationMs: 680,
    gapDurationMs: 180,
    inputSecondsPerRound: 22,
    speedInputSecondsPerRound: 12,
    speedPlaybackFactor: 0.72,
    scoreMultiplier: 1.0,
    difficultyScoreBonus: 0.0,
    mappedCoreDifficulty: SequenceMasterDifficulty.easy,
  ),
  medium(
    id: 'medium',
    label: 'Medium',
    subtitle: 'Balanced pace & 4-item start',
    startLength: 4,
    maxLength: 8,
    totalRounds: 6,
    displayDurationMs: 520,
    gapDurationMs: 150,
    inputSecondsPerRound: 18,
    speedInputSecondsPerRound: 10,
    speedPlaybackFactor: 0.68,
    scoreMultiplier: 1.25,
    difficultyScoreBonus: 10.0,
    mappedCoreDifficulty: SequenceMasterDifficulty.medium,
  ),
  hard(
    id: 'hard',
    label: 'Hard',
    subtitle: 'Fast playback & 5-item start',
    startLength: 5,
    maxLength: 10,
    totalRounds: 7,
    displayDurationMs: 380,
    gapDurationMs: 120,
    inputSecondsPerRound: 15,
    speedInputSecondsPerRound: 8,
    speedPlaybackFactor: 0.64,
    scoreMultiplier: 1.5,
    difficultyScoreBonus: 20.0,
    mappedCoreDifficulty: SequenceMasterDifficulty.hard,
  ),
  expert(
    id: 'expert',
    label: 'Expert',
    subtitle: 'Flash recall, up to 13 items & strict timers',
    startLength: 6,
    maxLength: 13,
    totalRounds: 8,
    displayDurationMs: 260,
    gapDurationMs: 90,
    inputSecondsPerRound: 12,
    speedInputSecondsPerRound: 6,
    speedPlaybackFactor: 0.60,
    scoreMultiplier: 1.8,
    difficultyScoreBonus: 25.0,
    mappedCoreDifficulty: SequenceMasterDifficulty.hard,
  );

  final String id;
  final String label;
  final String subtitle;
  final int startLength;
  final int maxLength;
  final int totalRounds;
  final int displayDurationMs;
  final int gapDurationMs;
  final int inputSecondsPerRound;
  final int speedInputSecondsPerRound;
  final double speedPlaybackFactor;
  final double scoreMultiplier;
  final double difficultyScoreBonus;
  final SequenceMasterDifficulty mappedCoreDifficulty;

  const SequenceGameDifficulty({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.startLength,
    required this.maxLength,
    required this.totalRounds,
    required this.displayDurationMs,
    required this.gapDurationMs,
    required this.inputSecondsPerRound,
    required this.speedInputSecondsPerRound,
    required this.speedPlaybackFactor,
    required this.scoreMultiplier,
    required this.difficultyScoreBonus,
    required this.mappedCoreDifficulty,
  });

  /// Effective presentation interval per item (ms), compressed for Speed Challenge
  /// and scaled slightly down when a player builds a speed streak.
  int effectiveDisplayMs({
    required SequenceGameMode mode,
    int currentStreak = 0,
  }) {
    if (!mode.hasSpeedPressure) return displayDurationMs;
    final scaled = (displayDurationMs * speedPlaybackFactor).round();
    final streakReduction = currentStreak * 12;
    return (scaled - streakReduction).clamp(140, displayDurationMs);
  }

  /// Effective blank gap between sequential highlights (ms).
  int effectiveGapMs({required SequenceGameMode mode}) {
    if (!mode.hasSpeedPressure) return gapDurationMs;
    return (gapDurationMs * speedPlaybackFactor).round().clamp(
      55,
      gapDurationMs,
    );
  }

  /// Effective per-round recall time limit in seconds.
  int effectiveInputSeconds({required SequenceGameMode mode}) {
    return mode.hasSpeedPressure
        ? speedInputSecondsPerRound
        : inputSecondsPerRound;
  }

  static SequenceGameDifficulty fromId(String id) {
    return SequenceGameDifficulty.values.firstWhere(
      (d) => d.id == id,
      orElse: () => SequenceGameDifficulty.medium,
    );
  }
}

/// Geometric shape identifiers used across Shape Sequence and multi-cue tiles.
enum SequenceShapeKind {
  circle('Circle'),
  triangle('Triangle'),
  square('Square'),
  diamond('Diamond'),
  star('Star'),
  hexagon('Hexagon');

  final String label;
  const SequenceShapeKind(this.label);
}

/// Logical token representing an interactive tile in a sequence round.
class SequenceTileSpec {
  final int id;
  final String label;
  final String shortCode;
  final SequenceShapeKind? shape;
  final int argbColor;

  const SequenceTileSpec({
    required this.id,
    required this.label,
    required this.shortCode,
    this.shape,
    required this.argbColor,
  });
}

/// Engine lifecycle phase decoupled from UI widgets.
enum SequenceEnginePhase {
  idle,
  preparing,
  showing,
  awaitingInput,
  roundSuccess,
  roundFailed,
  paused,
  completed,
}

/// Recorded outcome of a single completed or failed round inside a session.
class SequenceRoundRecord {
  final int roundNumber;
  final int sequenceLength;
  final List<int> shownSequence;
  final List<int> expectedSequence;
  final List<int> enteredSequence;
  final bool isCorrect;
  final bool timedOut;
  final int responseTimeMs;
  final int pointsEarned;

  const SequenceRoundRecord({
    required this.roundNumber,
    required this.sequenceLength,
    required this.shownSequence,
    required this.expectedSequence,
    required this.enteredSequence,
    required this.isCorrect,
    required this.timedOut,
    required this.responseTimeMs,
    required this.pointsEarned,
  });
}

/// Complete analytics and scoring snapshot produced when a session ends.
class SequenceSessionResult {
  final String sessionId;
  final SequenceGameMode mode;
  final SequenceGameDifficulty difficulty;
  final int totalRounds;
  final int correctAnswers;
  final int incorrectAnswers;
  final int highestSequenceCompleted;
  final int totalInputsCorrect;
  final int totalInputsWrong;
  final double accuracyPercentage;
  final int averageResponseTimeMs;
  final int totalScore;
  final double performanceScore;
  final int sessionDurationSeconds;
  final int bestStreak;
  final List<SequenceRoundRecord> rounds;
  final DateTime completedAt;

  const SequenceSessionResult({
    required this.sessionId,
    required this.mode,
    required this.difficulty,
    required this.totalRounds,
    required this.correctAnswers,
    required this.incorrectAnswers,
    required this.highestSequenceCompleted,
    required this.totalInputsCorrect,
    required this.totalInputsWrong,
    required this.accuracyPercentage,
    required this.averageResponseTimeMs,
    required this.totalScore,
    required this.performanceScore,
    required this.sessionDurationSeconds,
    required this.bestStreak,
    required this.rounds,
    required this.completedAt,
  });

  Map<String, dynamic> toSummaryJson() => {
    'sessionId': sessionId,
    'modeId': mode.id,
    'difficultyId': difficulty.id,
    'totalRounds': totalRounds,
    'correctAnswers': correctAnswers,
    'incorrectAnswers': incorrectAnswers,
    'highestSequenceCompleted': highestSequenceCompleted,
    'totalInputsCorrect': totalInputsCorrect,
    'totalInputsWrong': totalInputsWrong,
    'accuracyPercentage': accuracyPercentage,
    'averageResponseTimeMs': averageResponseTimeMs,
    'totalScore': totalScore,
    'performanceScore': performanceScore,
    'sessionDurationSeconds': sessionDurationSeconds,
    'bestStreak': bestStreak,
    'completedAt': completedAt.toIso8601String(),
  };

  factory SequenceSessionResult.fromSummaryJson(Map<String, dynamic> json) {
    return SequenceSessionResult(
      sessionId: json['sessionId'] as String? ?? '',
      mode: SequenceGameMode.fromId(json['modeId'] as String? ?? ''),
      difficulty: SequenceGameDifficulty.fromId(
        json['difficultyId'] as String? ?? '',
      ),
      totalRounds: (json['totalRounds'] as num?)?.toInt() ?? 0,
      correctAnswers: (json['correctAnswers'] as num?)?.toInt() ?? 0,
      incorrectAnswers: (json['incorrectAnswers'] as num?)?.toInt() ?? 0,
      highestSequenceCompleted:
          (json['highestSequenceCompleted'] as num?)?.toInt() ?? 0,
      totalInputsCorrect: (json['totalInputsCorrect'] as num?)?.toInt() ?? 0,
      totalInputsWrong: (json['totalInputsWrong'] as num?)?.toInt() ?? 0,
      accuracyPercentage:
          (json['accuracyPercentage'] as num?)?.toDouble() ?? 0.0,
      averageResponseTimeMs:
          (json['averageResponseTimeMs'] as num?)?.toInt() ?? 0,
      totalScore: (json['totalScore'] as num?)?.toInt() ?? 0,
      performanceScore: (json['performanceScore'] as num?)?.toDouble() ?? 0.0,
      sessionDurationSeconds:
          (json['sessionDurationSeconds'] as num?)?.toInt() ?? 0,
      bestStreak: (json['bestStreak'] as num?)?.toInt() ?? 0,
      rounds: const [],
      completedAt:
          DateTime.tryParse(json['completedAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

/// Aggregate historical statistics tracked for one specific game mode.
class SequenceModeStats {
  final SequenceGameMode mode;
  final int sessionsPlayed;
  final int bestScore;
  final int highestSequence;
  final int totalRounds;
  final int totalCorrectRounds;

  const SequenceModeStats({
    required this.mode,
    this.sessionsPlayed = 0,
    this.bestScore = 0,
    this.highestSequence = 0,
    this.totalRounds = 0,
    this.totalCorrectRounds = 0,
  });

  double get accuracyPercent =>
      totalRounds == 0 ? 0.0 : (totalCorrectRounds / totalRounds) * 100.0;

  Map<String, dynamic> toJson() => {
    'modeId': mode.id,
    'sessionsPlayed': sessionsPlayed,
    'bestScore': bestScore,
    'highestSequence': highestSequence,
    'totalRounds': totalRounds,
    'totalCorrectRounds': totalCorrectRounds,
  };

  factory SequenceModeStats.fromJson(Map<String, dynamic> json) {
    return SequenceModeStats(
      mode: SequenceGameMode.fromId(json['modeId'] as String? ?? ''),
      sessionsPlayed: (json['sessionsPlayed'] as num?)?.toInt() ?? 0,
      bestScore: (json['bestScore'] as num?)?.toInt() ?? 0,
      highestSequence: (json['highestSequence'] as num?)?.toInt() ?? 0,
      totalRounds: (json['totalRounds'] as num?)?.toInt() ?? 0,
      totalCorrectRounds: (json['totalCorrectRounds'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Lifetime persisted statistics for Sequence Master per player.
class SequencePlayerStats {
  final int sessionsPlayed;
  final int bestScore;
  final int highestSequenceCompleted;
  final int totalRounds;
  final int totalCorrectRounds;
  final int totalIncorrectRounds;
  final int totalResponseTimeMs;
  final int responseSampleCount;
  final int bestStreak;
  final Map<String, SequenceModeStats> perMode;
  final List<SequenceSessionResult> recentSessions;

  const SequencePlayerStats({
    this.sessionsPlayed = 0,
    this.bestScore = 0,
    this.highestSequenceCompleted = 0,
    this.totalRounds = 0,
    this.totalCorrectRounds = 0,
    this.totalIncorrectRounds = 0,
    this.totalResponseTimeMs = 0,
    this.responseSampleCount = 0,
    this.bestStreak = 0,
    this.perMode = const {},
    this.recentSessions = const [],
  });

  double get overallAccuracyPercent =>
      totalRounds == 0 ? 0.0 : (totalCorrectRounds / totalRounds) * 100.0;

  int get averageResponseTimeMs => responseSampleCount == 0
      ? 0
      : (totalResponseTimeMs / responseSampleCount).round();

  SequenceModeStats statsForMode(SequenceGameMode mode) =>
      perMode[mode.id] ?? SequenceModeStats(mode: mode);

  String encode() => jsonEncode({
    'sessionsPlayed': sessionsPlayed,
    'bestScore': bestScore,
    'highestSequenceCompleted': highestSequenceCompleted,
    'totalRounds': totalRounds,
    'totalCorrectRounds': totalCorrectRounds,
    'totalIncorrectRounds': totalIncorrectRounds,
    'totalResponseTimeMs': totalResponseTimeMs,
    'responseSampleCount': responseSampleCount,
    'bestStreak': bestStreak,
    'perMode': {for (final e in perMode.entries) e.key: e.value.toJson()},
    'recentSessions': [for (final s in recentSessions) s.toSummaryJson()],
  });

  static SequencePlayerStats decode(String raw) {
    if (raw.trim().isEmpty) return const SequencePlayerStats();
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final rawPerMode = map['perMode'] as Map<String, dynamic>? ?? const {};
      final perMode = <String, SequenceModeStats>{
        for (final e in rawPerMode.entries)
          e.key: SequenceModeStats.fromJson(e.value as Map<String, dynamic>),
      };
      final rawRecent = map['recentSessions'] as List<dynamic>? ?? const [];
      final recentSessions = <SequenceSessionResult>[
        for (final item in rawRecent)
          SequenceSessionResult.fromSummaryJson(item as Map<String, dynamic>),
      ];
      return SequencePlayerStats(
        sessionsPlayed: (map['sessionsPlayed'] as num?)?.toInt() ?? 0,
        bestScore: (map['bestScore'] as num?)?.toInt() ?? 0,
        highestSequenceCompleted:
            (map['highestSequenceCompleted'] as num?)?.toInt() ?? 0,
        totalRounds: (map['totalRounds'] as num?)?.toInt() ?? 0,
        totalCorrectRounds: (map['totalCorrectRounds'] as num?)?.toInt() ?? 0,
        totalIncorrectRounds:
            (map['totalIncorrectRounds'] as num?)?.toInt() ?? 0,
        totalResponseTimeMs: (map['totalResponseTimeMs'] as num?)?.toInt() ?? 0,
        responseSampleCount: (map['responseSampleCount'] as num?)?.toInt() ?? 0,
        bestStreak: (map['bestStreak'] as num?)?.toInt() ?? 0,
        perMode: perMode,
        recentSessions: recentSessions,
      );
    } catch (_) {
      return const SequencePlayerStats();
    }
  }
}

/// Mode-specific tile banks providing distinct visual/semantic cues per mode.
abstract class SequenceTileCatalog {
  static const List<SequenceTileSpec> colorTiles = [
    SequenceTileSpec(
      id: 0,
      label: 'Crimson',
      shortCode: 'C',
      shape: SequenceShapeKind.circle,
      argbColor: 0xFFE34B4B,
    ),
    SequenceTileSpec(
      id: 1,
      label: 'Cobalt',
      shortCode: 'B',
      shape: SequenceShapeKind.square,
      argbColor: 0xFF4DB4F5,
    ),
    SequenceTileSpec(
      id: 2,
      label: 'Emerald',
      shortCode: 'E',
      shape: SequenceShapeKind.triangle,
      argbColor: 0xFF00C878,
    ),
    SequenceTileSpec(
      id: 3,
      label: 'Amber',
      shortCode: 'A',
      shape: SequenceShapeKind.diamond,
      argbColor: 0xFFF59E0B,
    ),
    SequenceTileSpec(
      id: 4,
      label: 'Violet',
      shortCode: 'V',
      shape: SequenceShapeKind.star,
      argbColor: 0xFFA855F7,
    ),
    SequenceTileSpec(
      id: 5,
      label: 'Teal',
      shortCode: 'T',
      shape: SequenceShapeKind.hexagon,
      argbColor: 0xFF06B6D4,
    ),
  ];

  static const List<SequenceTileSpec> numberTiles = [
    SequenceTileSpec(id: 0, label: '1', shortCode: '1', argbColor: 0xFF4DB4F5),
    SequenceTileSpec(id: 1, label: '2', shortCode: '2', argbColor: 0xFF00C878),
    SequenceTileSpec(id: 2, label: '3', shortCode: '3', argbColor: 0xFFF59E0B),
    SequenceTileSpec(id: 3, label: '4', shortCode: '4', argbColor: 0xFFA855F7),
    SequenceTileSpec(id: 4, label: '5', shortCode: '5', argbColor: 0xFFEA438B),
    SequenceTileSpec(id: 5, label: '6', shortCode: '6', argbColor: 0xFF06B6D4),
    SequenceTileSpec(id: 6, label: '7', shortCode: '7', argbColor: 0xFFFF7043),
    SequenceTileSpec(id: 7, label: '8', shortCode: '8', argbColor: 0xFFA7FF4F),
    SequenceTileSpec(id: 8, label: '9', shortCode: '9', argbColor: 0xFF6366F1),
  ];

  static const List<SequenceTileSpec> shapeTiles = [
    SequenceTileSpec(
      id: 0,
      label: 'Circle',
      shortCode: 'O',
      shape: SequenceShapeKind.circle,
      argbColor: 0xFF00C878,
    ),
    SequenceTileSpec(
      id: 1,
      label: 'Triangle',
      shortCode: 'Δ',
      shape: SequenceShapeKind.triangle,
      argbColor: 0xFF4DB4F5,
    ),
    SequenceTileSpec(
      id: 2,
      label: 'Square',
      shortCode: '□',
      shape: SequenceShapeKind.square,
      argbColor: 0xFFF59E0B,
    ),
    SequenceTileSpec(
      id: 3,
      label: 'Diamond',
      shortCode: '◇',
      shape: SequenceShapeKind.diamond,
      argbColor: 0xFFEA438B,
    ),
    SequenceTileSpec(
      id: 4,
      label: 'Star',
      shortCode: '★',
      shape: SequenceShapeKind.star,
      argbColor: 0xFFA855F7,
    ),
    SequenceTileSpec(
      id: 5,
      label: 'Hexagon',
      shortCode: '⬡',
      shape: SequenceShapeKind.hexagon,
      argbColor: 0xFF06B6D4,
    ),
  ];

  static const List<SequenceTileSpec> reverseTiles = [
    SequenceTileSpec(
      id: 0,
      label: '1',
      shortCode: '1',
      shape: SequenceShapeKind.circle,
      argbColor: 0xFFF59E0B,
    ),
    SequenceTileSpec(
      id: 1,
      label: '2',
      shortCode: '2',
      shape: SequenceShapeKind.triangle,
      argbColor: 0xFF4DB4F5,
    ),
    SequenceTileSpec(
      id: 2,
      label: '3',
      shortCode: '3',
      shape: SequenceShapeKind.square,
      argbColor: 0xFF00C878,
    ),
    SequenceTileSpec(
      id: 3,
      label: '4',
      shortCode: '4',
      shape: SequenceShapeKind.diamond,
      argbColor: 0xFFEA438B,
    ),
    SequenceTileSpec(
      id: 4,
      label: '5',
      shortCode: '5',
      shape: SequenceShapeKind.star,
      argbColor: 0xFFA855F7,
    ),
    SequenceTileSpec(
      id: 5,
      label: '6',
      shortCode: '6',
      shape: SequenceShapeKind.hexagon,
      argbColor: 0xFFFF7043,
    ),
  ];

  static const List<SequenceTileSpec> speedTiles = [
    SequenceTileSpec(
      id: 0,
      label: 'A',
      shortCode: 'A',
      shape: SequenceShapeKind.circle,
      argbColor: 0xFFFF7043,
    ),
    SequenceTileSpec(
      id: 1,
      label: 'B',
      shortCode: 'B',
      shape: SequenceShapeKind.square,
      argbColor: 0xFF4DB4F5,
    ),
    SequenceTileSpec(
      id: 2,
      label: 'C',
      shortCode: 'C',
      shape: SequenceShapeKind.triangle,
      argbColor: 0xFF00C878,
    ),
    SequenceTileSpec(
      id: 3,
      label: 'D',
      shortCode: 'D',
      shape: SequenceShapeKind.diamond,
      argbColor: 0xFFF59E0B,
    ),
    SequenceTileSpec(
      id: 4,
      label: 'E',
      shortCode: 'E',
      shape: SequenceShapeKind.star,
      argbColor: 0xFFEA438B,
    ),
    SequenceTileSpec(
      id: 5,
      label: 'F',
      shortCode: 'F',
      shape: SequenceShapeKind.hexagon,
      argbColor: 0xFF06B6D4,
    ),
  ];

  static List<SequenceTileSpec> tilesForMode(SequenceGameMode mode) {
    switch (mode) {
      case SequenceGameMode.colorSequence:
        return colorTiles;
      case SequenceGameMode.numberRecall:
        return numberTiles;
      case SequenceGameMode.shapeSequence:
        return shapeTiles;
      case SequenceGameMode.reverseRecall:
        return reverseTiles;
      case SequenceGameMode.speedChallenge:
        return speedTiles;
    }
  }
}
