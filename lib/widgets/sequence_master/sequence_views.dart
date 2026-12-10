import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/daily_workout.dart';
import '../../models/sequence_engine_models.dart';
import '../../utils/app_colors.dart';
import '../custom_button.dart';
import '../gym_card.dart';
import 'sequence_tile_board.dart';

/// Responsive centered scroll container used by non-gameplay Sequence Master views.
class SequenceViewScroll extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  const SequenceViewScroll({
    super.key,
    required this.child,
    this.maxWidth = 760,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// 1. MAIN DASHBOARD VIEW
class SequenceDashboardView extends StatelessWidget {
  final SequenceGameMode selectedMode;
  final SequenceGameDifficulty selectedDifficulty;
  final SequencePlayerStats stats;
  final VoidCallback onStartTraining;
  final VoidCallback onOpenModes;
  final VoidCallback onOpenDifficulties;
  final VoidCallback onOpenStats;

  const SequenceDashboardView({
    super.key,
    required this.selectedMode,
    required this.selectedDifficulty,
    required this.stats,
    required this.onStartTraining,
    required this.onOpenModes,
    required this.onOpenDifficulties,
    required this.onOpenStats,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = selectedMode.accentColor(isDark: isDark);
    final diffColor = selectedDifficulty.badgeColor(isDark: isDark);
    final mutedColor = isDark
        ? AppColors.textSecondaryDark
        : AppColors.textSecondaryLight;

    return SequenceViewScroll(
      key: const ValueKey('sequence-dashboard-view'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Card
          GymCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: accent.withAlpha(24),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: accent.withAlpha(90)),
                      ),
                      child: Icon(selectedMode.icon, color: accent, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'SEQUENCE MASTER',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.barlowCondensed(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                            ),
                          ),
                          Text(
                            'Working memory, pattern order & rapid recall',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13,
                              color: mutedColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _QuickStatPill(
                      label: 'HIGHEST SEQ',
                      value: stats.highestSequenceCompleted == 0
                          ? '--'
                          : '${stats.highestSequenceCompleted}',
                      accent: accent,
                    ),
                    _QuickStatPill(
                      label: 'BEST SCORE',
                      value: stats.bestScore == 0 ? '--' : '${stats.bestScore}',
                      accent: AppColors.accentAmber,
                    ),
                    _QuickStatPill(
                      label: 'ACCURACY',
                      value: stats.sessionsPlayed == 0
                          ? '--'
                          : '${stats.overallAccuracyPercent.round()}%',
                      accent: AppColors.accentEmerald,
                    ),
                    _QuickStatPill(
                      label: 'SESSIONS',
                      value: '${stats.sessionsPlayed}',
                      accent: AppColors.memoryBlue,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Active Loadout + Start CTA
          GymCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'READY CONFIGURATION',
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: mutedColor,
                  ),
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth >= 540;
                    final modeCard = _ConfigTile(
                      key: const ValueKey('sequence-open-modes'),
                      label: 'GAME MODE',
                      value: selectedMode.title,
                      detail: selectedMode.tagline,
                      icon: selectedMode.icon,
                      accent: accent,
                      onTap: onOpenModes,
                    );
                    final diffCard = _ConfigTile(
                      key: const ValueKey('sequence-open-difficulties'),
                      label: 'DIFFICULTY',
                      value: selectedDifficulty.label,
                      detail:
                          'Start ${selectedDifficulty.startLength} • '
                          '${selectedDifficulty.totalRounds} rounds • '
                          '${selectedDifficulty.effectiveInputSeconds(mode: selectedMode)}s',
                      icon: Icons.tune_rounded,
                      accent: diffColor,
                      onTap: onOpenDifficulties,
                    );
                    if (isWide) {
                      return Row(
                        children: [
                          Expanded(child: modeCard),
                          const SizedBox(width: 12),
                          Expanded(child: diffCard),
                        ],
                      );
                    }
                    return Column(
                      children: [
                        modeCard,
                        const SizedBox(height: 10),
                        diffCard,
                      ],
                    );
                  },
                ),
                const SizedBox(height: 18),
                CustomButton(
                  key: const ValueKey('sequence-start-button'),
                  label: 'Start Training',
                  icon: Icons.play_arrow_rounded,
                  width: double.infinity,
                  onPressed: onStartTraining,
                ),
                const SizedBox(height: 10),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isNarrow = constraints.maxWidth < 420;
                    final modesBtn = CustomButton(
                      key: const ValueKey('sequence-modes-button'),
                      label: 'All 5 Modes',
                      icon: Icons.grid_view_rounded,
                      style: CustomButtonStyle.outline,
                      width: isNarrow ? double.infinity : null,
                      onPressed: onOpenModes,
                    );
                    final statsBtn = CustomButton(
                      key: const ValueKey('sequence-stats-button'),
                      label: 'Statistics',
                      icon: Icons.bar_chart_rounded,
                      style: CustomButtonStyle.secondary,
                      width: isNarrow ? double.infinity : null,
                      onPressed: onOpenStats,
                    );
                    if (isNarrow) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          modesBtn,
                          const SizedBox(height: 8),
                          statsBtn,
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: modesBtn),
                        const SizedBox(width: 10),
                        Expanded(child: statsBtn),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 2. GAME MODE SELECTION VIEW (5 DISTINCT MODES)
class SequenceModeSelectView extends StatelessWidget {
  final SequenceGameMode selectedMode;
  final SequencePlayerStats stats;
  final ValueChanged<SequenceGameMode> onSelectMode;
  final VoidCallback onContinueToDifficulty;

  const SequenceModeSelectView({
    super.key,
    required this.selectedMode,
    required this.stats,
    required this.onSelectMode,
    required this.onContinueToDifficulty,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final muted = isDark
        ? AppColors.textSecondaryDark
        : AppColors.textSecondaryLight;

    return SequenceViewScroll(
      key: const ValueKey('sequence-mode-select-view'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Choose Training Mode',
            style: GoogleFonts.barlowCondensed(
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Five cognitive sequence modes sharing adaptive progression and accuracy tracking.',
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
          const SizedBox(height: 16),
          for (final mode in SequenceGameMode.values) ...[
            Builder(
              builder: (context) {
                final accent = mode.accentColor(isDark: isDark);
                final isSelected = mode == selectedMode;
                final modeStats = stats.statsForMode(mode);

                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: GymCard(
                    key: ValueKey('sequence-mode-${mode.id}'),
                    padding: const EdgeInsets.all(14),
                    borderColor: isSelected ? accent : null,
                    backgroundColor: isSelected
                        ? accent.withAlpha(isDark ? 24 : 14)
                        : null,
                    onTap: () => onSelectMode(mode),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: accent.withAlpha(24),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: accent.withAlpha(90)),
                          ),
                          child: Icon(mode.icon, color: accent, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      mode.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                  if (mode.isReverseOrder)
                                    _ModeTagBadge(
                                      label: 'REVERSE',
                                      color: accent,
                                    )
                                  else if (mode.hasSpeedPressure)
                                    _ModeTagBadge(
                                      label: 'TIMED',
                                      color: accent,
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                mode.description,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: muted,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 10,
                                runSpacing: 4,
                                children: [
                                  Text(
                                    'Tiles: ${mode.tileCount}',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: accent,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    'Best: ${modeStats.bestScore} pts',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: muted,
                                    ),
                                  ),
                                  Text(
                                    'Max Len: ${modeStats.highestSequence}',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: muted,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          isSelected
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          color: isSelected ? accent : muted,
                          size: 20,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
          const SizedBox(height: 8),
          CustomButton(
            key: const ValueKey('sequence-mode-continue-button'),
            label: 'Select Difficulty',
            icon: Icons.arrow_forward_rounded,
            width: double.infinity,
            onPressed: onContinueToDifficulty,
          ),
        ],
      ),
    );
  }
}

/// 3. DIFFICULTY SELECTION VIEW (EASY, MEDIUM, HARD, EXPERT)
class SequenceDifficultySelectView extends StatelessWidget {
  final SequenceGameMode selectedMode;
  final SequenceGameDifficulty selectedDifficulty;
  final ValueChanged<SequenceGameDifficulty> onSelectDifficulty;
  final VoidCallback onStartSession;

  const SequenceDifficultySelectView({
    super.key,
    required this.selectedMode,
    required this.selectedDifficulty,
    required this.onSelectDifficulty,
    required this.onStartSession,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final muted = isDark
        ? AppColors.textSecondaryDark
        : AppColors.textSecondaryLight;

    return SequenceViewScroll(
      key: const ValueKey('sequence-difficulty-select-view'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Select Difficulty — ${selectedMode.title}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.barlowCondensed(
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Difficulty scales sequence start length, presentation pace, round count, and recall deadlines.',
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
          const SizedBox(height: 16),
          for (final diff in SequenceGameDifficulty.values) ...[
            Builder(
              builder: (context) {
                final color = diff.badgeColor(isDark: isDark);
                final isSelected = diff == selectedDifficulty;
                final displayMs = diff.effectiveDisplayMs(mode: selectedMode);
                final inputSec = diff.effectiveInputSeconds(mode: selectedMode);

                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: GymCard(
                    key: ValueKey('sequence-difficulty-${diff.id}'),
                    padding: const EdgeInsets.all(14),
                    borderColor: isSelected ? color : null,
                    backgroundColor: isSelected
                        ? color.withAlpha(isDark ? 24 : 14)
                        : null,
                    onTap: () => onSelectDifficulty(diff),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                diff.label,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: isSelected ? color : null,
                                ),
                              ),
                            ),
                            _ModeTagBadge(
                              label: '${diff.scoreMultiplier}x SCORE',
                              color: color,
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              isSelected
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              color: isSelected ? color : muted,
                              size: 20,
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          diff.subtitle,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: muted,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 12,
                          runSpacing: 4,
                          children: [
                            Text(
                              'Length: ${diff.startLength}-${diff.maxLength}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'Rounds: ${diff.totalRounds}',
                              style: theme.textTheme.labelSmall,
                            ),
                            Text(
                              'Flash: ${displayMs}ms',
                              style: theme.textTheme.labelSmall,
                            ),
                            Text(
                              'Recall Limit: ${inputSec}s',
                              style: theme.textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
          const SizedBox(height: 10),
          CustomButton(
            key: const ValueKey('sequence-difficulty-start-button'),
            label: 'Begin ${selectedDifficulty.label} Session',
            icon: Icons.play_arrow_rounded,
            width: double.infinity,
            onPressed: onStartSession,
          ),
        ],
      ),
    );
  }
}

/// 4. RESULTS VIEW
class SequenceResultsView extends StatelessWidget {
  final SequenceSessionResult summary;
  final int xpEarned;
  final int logicPointsEarned;
  final PersonalBestDiff? pbDiff;
  final bool isModePersonalBest;
  final VoidCallback onPlayAgain;
  final VoidCallback onChangeMode;
  final VoidCallback onViewStats;
  final VoidCallback onReturnToGames;

  const SequenceResultsView({
    super.key,
    required this.summary,
    required this.xpEarned,
    required this.logicPointsEarned,
    required this.pbDiff,
    required this.isModePersonalBest,
    required this.onPlayAgain,
    required this.onChangeMode,
    required this.onViewStats,
    required this.onReturnToGames,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = summary.mode.accentColor(isDark: isDark);
    final muted = isDark
        ? AppColors.textSecondaryDark
        : AppColors.textSecondaryLight;
    final hasAnyPb = isModePersonalBest || (pbDiff?.hasAnyRecord ?? false);
    final tiles = SequenceTileCatalog.tilesForMode(summary.mode);

    String formatSeq(List<int> ids) {
      return ids
          .map((id) => (id >= 0 && id < tiles.length) ? tiles[id].label : '?')
          .join(' -> ');
    }

    return SequenceViewScroll(
      key: const ValueKey('sequence-results-view'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GymCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Icon(
                  summary.accuracyPercentage >= 70
                      ? Icons.emoji_events_rounded
                      : Icons.psychology_rounded,
                  color: accent,
                  size: 40,
                ),
                const SizedBox(height: 8),
                Text(
                  'Session Complete',
                  style: GoogleFonts.barlowCondensed(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${summary.mode.title} • ${summary.difficulty.label} Tier',
                  style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                ),
                if (hasAnyPb) ...[
                  const SizedBox(height: 10),
                  _ModeTagBadge(
                    label: 'NEW PERSONAL BEST',
                    color: AppColors.accentAmber,
                  ),
                ],
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    _ModeTagBadge(
                      label: '+$xpEarned XP',
                      color: AppColors.accentAmber,
                    ),
                    _ModeTagBadge(
                      label: '+$logicPointsEarned logic pts',
                      color: AppColors.accentEmerald,
                    ),
                    _ModeTagBadge(
                      label: 'Perf ${summary.performanceScore.round()}/100',
                      color: accent,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Full 8-metric performance grid
          GymCard(
            padding: const EdgeInsets.all(16),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth >= 520 ? 4 : 2;
                final items = [
                  (
                    'Highest Sequence',
                    summary.highestSequenceCompleted == 0
                        ? '0'
                        : '${summary.highestSequenceCompleted} items',
                    accent,
                  ),
                  (
                    'Correct Answers',
                    '${summary.correctAnswers} / ${summary.totalRounds}',
                    AppColors.accentEmerald,
                  ),
                  (
                    'Incorrect Answers',
                    '${summary.incorrectAnswers}',
                    AppColors.errorRed,
                  ),
                  (
                    'Accuracy',
                    '${summary.accuracyPercentage.round()}%',
                    AppColors.memoryBlue,
                  ),
                  (
                    'Avg Response',
                    '${(summary.averageResponseTimeMs / 1000).toStringAsFixed(2)}s',
                    AppColors.accentCyan,
                  ),
                  (
                    'Total Score',
                    '${summary.totalScore}',
                    AppColors.accentAmber,
                  ),
                  ('Duration', '${summary.sessionDurationSeconds}s', muted),
                  (
                    'Best Streak',
                    'x${summary.bestStreak}',
                    AppColors.logicPink,
                  ),
                ];

                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final item in items)
                      SizedBox(
                        width:
                            (constraints.maxWidth - 10 * (cols - 1)) / cols -
                            0.5,
                        child: _ResultMetricTile(
                          label: item.$1,
                          value: item.$2,
                          accent: item.$3,
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 14),

          if (summary.rounds.isNotEmpty) ...[
            Text(
              'Round Breakdown',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            for (final r in summary.rounds)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GymCard(
                  key: ValueKey('sequence-round-review-${r.roundNumber}'),
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            r.isCorrect
                                ? Icons.check_circle_rounded
                                : Icons.cancel_rounded,
                            size: 18,
                            color: r.isCorrect
                                ? AppColors.accentEmerald
                                : AppColors.errorRed,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Round ${r.roundNumber} • Length ${r.sequenceLength}',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            r.timedOut
                                ? 'Timed Out'
                                : (r.isCorrect
                                      ? '+${r.pointsEarned} pts'
                                      : 'Missed'),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: r.isCorrect
                                  ? AppColors.accentEmerald
                                  : AppColors.errorRed,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Expected: ${formatSeq(r.expectedSequence)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
          ],

          LayoutBuilder(
            builder: (context, constraints) {
              final stacked = constraints.maxWidth < 500;
              final playAgain = CustomButton(
                key: const ValueKey('sequence-replay-button'),
                label: 'Play Again',
                icon: Icons.replay_rounded,
                width: stacked ? double.infinity : null,
                onPressed: onPlayAgain,
              );
              final changeMode = CustomButton(
                key: const ValueKey('sequence-results-modes-button'),
                label: 'Change Mode',
                icon: Icons.grid_view_rounded,
                style: CustomButtonStyle.secondary,
                width: stacked ? double.infinity : null,
                onPressed: onChangeMode,
              );
              if (stacked) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [playAgain, const SizedBox(height: 8), changeMode],
                );
              }
              return Row(
                children: [
                  Expanded(child: playAgain),
                  const SizedBox(width: 10),
                  Expanded(child: changeMode),
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, constraints) {
              final stacked = constraints.maxWidth < 500;
              final viewStats = CustomButton(
                key: const ValueKey('sequence-results-stats-button'),
                label: 'View Statistics',
                icon: Icons.bar_chart_rounded,
                style: CustomButtonStyle.outline,
                width: stacked ? double.infinity : null,
                onPressed: onViewStats,
              );
              final toGames = CustomButton(
                key: const ValueKey('sequence-games-button'),
                label: 'Back to Games',
                icon: Icons.sports_esports_rounded,
                style: CustomButtonStyle.outline,
                width: stacked ? double.infinity : null,
                onPressed: onReturnToGames,
              );
              if (stacked) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [viewStats, const SizedBox(height: 8), toGames],
                );
              }
              return Row(
                children: [
                  Expanded(child: viewStats),
                  const SizedBox(width: 10),
                  Expanded(child: toGames),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// 5. STATISTICS VIEW
class SequenceStatsView extends StatelessWidget {
  final SequencePlayerStats stats;
  final VoidCallback onStartTraining;

  const SequenceStatsView({
    super.key,
    required this.stats,
    required this.onStartTraining,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final muted = isDark
        ? AppColors.textSecondaryDark
        : AppColors.textSecondaryLight;

    return SequenceViewScroll(
      key: const ValueKey('sequence-stats-view'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Sequence Statistics',
            style: GoogleFonts.barlowCondensed(
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Lifetime performance across all five Sequence Master training modes.',
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
          const SizedBox(height: 14),
          GymCard(
            padding: const EdgeInsets.all(16),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth >= 500 ? 3 : 2;
                final overview = [
                  ('Sessions', '${stats.sessionsPlayed}', AppColors.memoryBlue),
                  ('Best Score', '${stats.bestScore}', AppColors.accentAmber),
                  (
                    'Highest Seq',
                    '${stats.highestSequenceCompleted}',
                    AppColors.logicPink,
                  ),
                  (
                    'Overall Accuracy',
                    '${stats.overallAccuracyPercent.round()}%',
                    AppColors.accentEmerald,
                  ),
                  (
                    'Avg Response',
                    '${(stats.averageResponseTimeMs / 1000).toStringAsFixed(2)}s',
                    AppColors.accentCyan,
                  ),
                  (
                    'Best Streak',
                    'x${stats.bestStreak}',
                    AppColors.eventOrange,
                  ),
                ];
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final item in overview)
                      SizedBox(
                        width:
                            (constraints.maxWidth - 10 * (cols - 1)) / cols -
                            0.5,
                        child: _ResultMetricTile(
                          label: item.$1,
                          value: item.$2,
                          accent: item.$3,
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Mode Mastery Breakdown',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          for (final mode in SequenceGameMode.values) ...[
            Builder(
              builder: (context) {
                final mStats = stats.statsForMode(mode);
                final accent = mode.accentColor(isDark: isDark);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: GymCard(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Icon(mode.icon, color: accent, size: 22),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                mode.title,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${mStats.sessionsPlayed} runs • '
                                'Best ${mStats.bestScore} pts • '
                                'Max Len ${mStats.highestSequence}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          mStats.sessionsPlayed == 0
                              ? '--'
                              : '${mStats.accuracyPercent.round()}%',
                          style: GoogleFonts.rajdhani(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
          if (stats.recentSessions.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Recent Sessions',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            for (final run in stats.recentSessions.take(5))
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: GymCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${run.mode.title} (${run.difficulty.label})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${run.totalScore} pts • ${run.accuracyPercentage.round()}%',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: run.mode.accentColor(isDark: isDark),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
          const SizedBox(height: 12),
          CustomButton(
            label: 'Start New Session',
            icon: Icons.play_arrow_rounded,
            width: double.infinity,
            onPressed: onStartTraining,
          ),
        ],
      ),
    );
  }
}

class _QuickStatPill extends StatelessWidget {
  final String label;
  final String value;
  final Color accent;

  const _QuickStatPill({
    required this.label,
    required this.value,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: accent.withAlpha(isDark ? 20 : 14),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withAlpha(75)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.spaceGrotesk(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: isDark
                  ? AppColors.textSecondaryDark
                  : AppColors.textSecondaryLight,
            ),
          ),
          Text(
            value,
            style: GoogleFonts.rajdhani(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }
}

class _ConfigTile extends StatelessWidget {
  final String label;
  final String value;
  final String detail;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;

  const _ConfigTile({
    super.key,
    required this.label,
    required this.value,
    required this.detail,
    required this.icon,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Material(
      color: isDark ? AppColors.surfaceRaised : AppColors.groundLight,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: accent.withAlpha(90)),
          ),
          child: Row(
            children: [
              Icon(icon, color: accent, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? AppColors.textSecondaryDark
                            : AppColors.textSecondaryLight,
                      ),
                    ),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: isDark
                            ? AppColors.textSecondaryDark
                            : AppColors.textSecondaryLight,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: accent),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModeTagBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _ModeTagBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withAlpha(24),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withAlpha(90)),
      ),
      child: Text(
        label,
        style: GoogleFonts.spaceGrotesk(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _ResultMetricTile extends StatelessWidget {
  final String label;
  final String value;
  final Color accent;

  const _ResultMetricTile({
    required this.label,
    required this.value,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceRaised : AppColors.groundLight,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withAlpha(70)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11,
              color: isDark
                  ? AppColors.textSecondaryDark
                  : AppColors.textSecondaryLight,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.rajdhani(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }
}
