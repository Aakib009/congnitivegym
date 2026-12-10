import 'package:flutter/material.dart';

import '../utils/app_colors.dart';

/// Canonical definition for a cognitive training game module across the platform.
class CognitiveGameMeta {
  final String cardId;
  final String exerciseType;
  final String title;
  final String subtitle;
  final String category;
  final String modeTag;
  final String actionLabel;
  final IconData icon;
  final IconData outlinedIcon;
  final Color accentColor;
  final String route;
  final String? coverAsset;
  final String durationTag;

  const CognitiveGameMeta({
    required this.cardId,
    required this.exerciseType,
    required this.title,
    required this.subtitle,
    required this.category,
    required this.modeTag,
    required this.actionLabel,
    required this.icon,
    required this.outlinedIcon,
    required this.accentColor,
    required this.route,
    this.coverAsset,
    this.durationTag = '2m',
  });
}

/// Single source of truth for all six Cognitive Gym training games.
abstract final class GameCatalog {
  GameCatalog._();

  static const List<CognitiveGameMeta> allGames = [
    CognitiveGameMeta(
      cardId: 'OBSERVATION',
      exerciseType: 'observation_challenge',
      title: 'Observation Challenge',
      subtitle:
          'Memorize rich visual scenes under pressure, then answer sharp recall checks.',
      category: 'Observation',
      modeTag: 'Visual Memory • Recall',
      actionLabel: 'Play',
      icon: Icons.visibility_rounded,
      outlinedIcon: Icons.visibility_outlined,
      accentColor: AppColors.memoryBlue,
      route: '/observation-challenge',
      coverAsset: 'assets/images/observation/StudyRoomProject.jpeg',
      durationTag: '90s Trial',
    ),
    CognitiveGameMeta(
      cardId: 'DECISION',
      exerciseType: 'scenario_lab',
      title: 'Scenario Lab',
      subtitle:
          'Weigh strategic stakes and high-pressure ethical trade-offs in branching crises.',
      category: 'Decision',
      modeTag: 'Strategy • Trade-Offs',
      actionLabel: 'Play',
      icon: Icons.alt_route_rounded,
      outlinedIcon: Icons.alt_route_outlined,
      accentColor: AppColors.eventOrange,
      route: '/scenario-lab',
      coverAsset: 'assets/images/Scenario/VillageBudgetCrisis.jpeg',
      durationTag: '2m Lab',
    ),
    CognitiveGameMeta(
      cardId: 'CREATIVITY',
      exerciseType: 'story_builder',
      title: 'Story Builder',
      subtitle:
          'Weave high-velocity stories around mandatory anchor words for fluency mastery.',
      category: 'Creativity',
      modeTag: 'Fluency • Synthesis',
      actionLabel: 'Play',
      icon: Icons.auto_stories_rounded,
      outlinedIcon: Icons.auto_stories_outlined,
      accentColor: AppColors.mathYellow,
      route: '/story-builder',
      coverAsset: 'assets/images/Scenario/AncientForestConversation.jpeg',
      durationTag: 'Open Sprint',
    ),
    CognitiveGameMeta(
      cardId: 'LOGIC',
      exerciseType: 'debate_arena',
      title: 'Debate Arena',
      subtitle:
          'Spar logically against structured counterarguments with live tactical prompts.',
      category: 'Logic',
      modeTag: 'Dialectics • Logic',
      actionLabel: 'Play',
      icon: Icons.forum_rounded,
      outlinedIcon: Icons.forum_outlined,
      accentColor: AppColors.puzzleGreen,
      route: '/debate-arena',
      coverAsset: 'assets/images/HardworkVsTalentDebate.jpeg',
      durationTag: '3m Duel',
    ),
    CognitiveGameMeta(
      cardId: 'SEQUENCE',
      exerciseType: 'sequence_master',
      title: 'Sequence Master',
      subtitle:
          'Train Color, Number, Shape, Reverse Recall, and Speed Challenge sequences.',
      category: 'Logic',
      modeTag: '5 Modes • 4 Tiers',
      actionLabel: 'Play',
      icon: Icons.timeline_rounded,
      outlinedIcon: Icons.timeline_rounded,
      accentColor: AppColors.logicPink,
      route: '/sequence-master',
      durationTag: 'Memory & Speed',
    ),
    CognitiveGameMeta(
      cardId: 'SPOT_DIFFERENCE',
      exerciseType: 'spot_the_difference',
      title: 'Spot the Difference',
      subtitle:
          'Hunt crisp illustrated pairs side-by-side with radar sweeps and focus streaks.',
      category: 'Observation',
      modeTag: 'Precision Scan • Radar',
      actionLabel: 'Play',
      icon: Icons.center_focus_strong_rounded,
      outlinedIcon: Icons.center_focus_strong_outlined,
      accentColor: AppColors.memoryBlue,
      route: '/spot-the-difference',
      coverAsset:
          'assets/images/spot_difference/easy/level_01_study_room/image_A.jpg',
      durationTag: '9 Levels',
    ),
  ];

  static final Map<String, CognitiveGameMeta> byExerciseType = {
    for (final game in allGames) game.exerciseType: game,
  };

  static final Map<String, CognitiveGameMeta> byCardId = {
    for (final game in allGames) game.cardId: game,
  };

  /// Maps analytics weakest-skill label to the most targeted game module.
  static CognitiveGameMeta gameForSkill(String skillName) {
    switch (skillName.toLowerCase()) {
      case 'creativity':
        return byExerciseType['story_builder']!;
      case 'observation':
        return byExerciseType['spot_the_difference']!;
      case 'memory':
        return byExerciseType['observation_challenge']!;
      case 'decision making':
        return byExerciseType['scenario_lab']!;
      case 'critical thinking':
      case 'logic':
      default:
        return byExerciseType['sequence_master']!;
    }
  }
}
