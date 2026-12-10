import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../constants/game_catalog.dart';
import '../models/cognitive_analytics_model.dart';
import '../models/daily_workout.dart';
import '../models/rank_model.dart';
import '../models/user_profile.dart';
import '../routes/app_router.dart';
import '../services/analytics_service.dart';
import '../services/daily_workout_service.dart';
import '../services/personal_best_service.dart';
import '../services/progress_service.dart';
import '../services/sound_service.dart';
import '../utils/app_colors.dart';
import '../widgets/cognitive_index_gauge.dart';
import '../widgets/game_showcase_card.dart';
import '../widgets/gym_card.dart';
import '../widgets/raccoon_avatar.dart';
import '../widgets/rank_arena_card.dart';
import '../widgets/section_header.dart';

/// Home screen for Cognitive Gym: Rank Arena, live Daily Challenges & missions,
/// adaptive 3-stage Daily Brain Circuit, all 6 training modules with Personal Bests,
/// and Cognitive Index telemetry.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _selectedCategory = 'ALL';

  static const _categoryTabs = [
    ('All', 'ALL'),
    ('Creativity', 'CREATIVITY'),
    ('Observation', 'OBSERVATION'),
    ('Logic', 'LOGIC'),
    ('Decision', 'DECISION'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return ListenableBuilder(
      listenable: Listenable.merge([
        ProgressService.instance,
        DailyWorkoutService.instance,
        PersonalBestService.instance,
        AnalyticsService.instance,
      ]),
      builder: (context, _) {
        final user = ProgressService.instance.userProfile;
        final currentRank = CognitiveRank.getRankForProfile(user);
        final analytics = AnalyticsService.instance.analyticsData;
        final daily = DailyWorkoutService.instance;
        final rating = DailyWorkoutService.computeCognitiveRating(
          user: user,
          analytics: analytics,
        );
        final circuit = daily.getDailyCircuit(analytics: analytics);
        final notifications = daily.buildNotifications(
          user: user,
          analytics: analytics,
        );
        final hasHighlights = notifications.any((n) => n.isHighlight);

        return Scaffold(
          appBar: _buildTopBar(
            context,
            user,
            currentRank,
            notifications,
            hasHighlights,
          ),
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 960;

                final mainStage = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    RankArenaCard(user: user),
                    const SizedBox(height: 16),
                    _buildDailyChallengesBanner(context, daily, isDark),
                    const SizedBox(height: 16),
                    _buildDailyCircuitCard(
                      context,
                      daily,
                      circuit,
                      analytics,
                      isDark,
                    ),
                    const SizedBox(height: 16),
                    _buildCategoryFilterSection(context, isDark),
                    const SizedBox(height: 16),
                    _buildWorkoutModulesGrid(context, isDark),
                  ],
                );

                final sideColumn = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SectionHeader(
                      title: 'Telemetry overview',
                      subtitle: 'Cognitive Index and live performance metrics',
                    ),
                    const SizedBox(height: 8),
                    CognitiveIndexGauge(
                      rating: rating,
                      onTrainRecommended: () =>
                          context.push(rating.recommendedRoute),
                    ),
                    const SizedBox(height: 12),
                    _buildTelemetryGrid(context, user, daily, isDark),
                  ],
                );

                return SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 16,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1600),
                      child: isWide
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(flex: 7, child: mainStage),
                                const SizedBox(width: 20),
                                Expanded(flex: 5, child: sideColumn),
                              ],
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                mainStage,
                                const SizedBox(height: 16),
                                sideColumn,
                              ],
                            ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  /// Top app bar: raccoon avatar on top-left, prominent title, notifications and telemetry actions.
  PreferredSizeWidget _buildTopBar(
    BuildContext context,
    UserProfile user,
    CognitiveRank currentRank,
    List<PlatformNotificationItem> notifications,
    bool hasHighlights,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final badgeColor = isDark
        ? AppColors.brandLime
        : AppColors.primaryLimeLight;

    return AppBar(
      leadingWidth: 64,
      leading: Padding(
        padding: const EdgeInsets.only(left: 14.0),
        child: Align(
          alignment: Alignment.centerLeft,
          child: RaccoonAvatar(
            size: 40,
            avatarId: user.avatarId,
            onTap: () {
              Scaffold.of(context).openDrawer();
            },
          ),
        ),
      ),
      title: Text(
        'Cognitive Gym',
        style:
            (Theme.of(context).appBarTheme.titleTextStyle ??
                    GoogleFonts.rajdhani(
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.2,
                    ))
                .copyWith(fontSize: 22),
      ),
      actions: [
        Stack(
          alignment: Alignment.center,
          children: [
            IconButton(
              icon: const Icon(Icons.notifications_none_outlined),
              tooltip: 'Notifications',
              onPressed: () => _showNotificationsDialog(context, notifications),
            ),
            if (hasHighlights)
              Positioned(
                right: 11,
                top: 11,
                child: Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: badgeColor,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
        IconButton(
          icon: const Icon(Icons.insights_outlined),
          tooltip: 'Cognitive analytics',
          onPressed: () => context.push(AppRouter.analyticsRoute),
        ),
        const SizedBox(width: 8),
      ],
    );
  }

  void _showNotificationsDialog(
    BuildContext context,
    List<PlatformNotificationItem> items,
  ) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final lime = isDark ? AppColors.brandLime : AppColors.primaryLimeLight;

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: isDark
              ? AppColors.surface
              : AppColors.surfaceLightClean,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: isDark
                  ? AppColors.borderSubtle
                  : AppColors.borderLightClean,
            ),
          ),
          title: Row(
            children: [
              Icon(
                Icons.notifications_none_outlined,
                size: 20,
                color: isDark
                    ? AppColors.textSecondary
                    : AppColors.textSecondaryLight,
              ),
              const SizedBox(width: 8),
              Text(
                'Notifications',
                style: GoogleFonts.barlowCondensed(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: isDark
                      ? AppColors.textPrimary
                      : AppColors.textPrimaryLight,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < items.length; i++) ...[
                _buildNotificationItem(
                  context: ctx,
                  item: items[i],
                  color: items[i].isHighlight ? lime : AppColors.memoryBlue,
                  isDark: isDark,
                ),
                if (i != items.length - 1) const SizedBox(height: 12),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Dismiss'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildNotificationItem({
    required BuildContext context,
    required PlatformNotificationItem item,
    required Color color,
    required bool isDark,
  }) {
    return InkWell(
      onTap: item.actionRoute != null
          ? () {
              Navigator.pop(context);
              this.context.push(item.actionRoute!);
            }
          : null,
      borderRadius: BorderRadius.circular(8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 6),
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        item.title,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? AppColors.textPrimary
                              : AppColors.textPrimaryLight,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      item.tag,
                      style: GoogleFonts.barlowCondensed(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: color,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  item.description,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    color: isDark
                        ? AppColors.textSecondary
                        : AppColors.textSecondaryLight,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Daily challenges: real today-scoped domain progress, countdown to reset,
  /// and claimable daily missions.
  Widget _buildDailyChallengesBanner(
    BuildContext context,
    DailyWorkoutService daily,
    bool isDark,
  ) {
    const targetExercises = 4;
    final completedInDay = daily.completedToday.clamp(0, targetExercises);
    final progress = (completedInDay / targetExercises).clamp(0.0, 1.0);
    final domainsToday = daily.completedDomainsToday;
    final quests = daily.getDailyQuests();
    final timeLeft = DailyWorkoutService.formatTimeUntilMidnight();

    return GymCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Daily challenges',
                      style: GoogleFonts.barlowCondensed(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? AppColors.textPrimary
                            : AppColors.textPrimaryLight,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Train across domains today to unlock bonus mission XP',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        color: isDark
                            ? AppColors.textSecondary
                            : AppColors.textSecondaryLight,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.schedule_outlined,
                      size: 14,
                      color: isDark
                          ? AppColors.textMuted
                          : AppColors.textMutedLight,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      timeLeft,
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? AppColors.textMuted
                            : AppColors.textMutedLight,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.surfaceContainerLowest
                  : AppColors.groundLight,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isDark
                    ? AppColors.borderSubtle
                    : AppColors.borderLightClean,
              ),
            ),
            child: Row(
              children: [
                Text(
                  '$completedInDay of $targetExercises',
                  style: GoogleFonts.barlowCondensed(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? AppColors.textPrimary
                        : AppColors.textPrimaryLight,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 8,
                      backgroundColor: isDark
                          ? AppColors.surfaceContainerHighest
                          : AppColors.borderLightClean,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        isDark
                            ? AppColors.brandLime
                            : AppColors.primaryLimeLight,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Icon(
                  completedInDay >= targetExercises
                      ? Icons.emoji_events_rounded
                      : Icons.emoji_events_outlined,
                  size: 16,
                  color: completedInDay >= targetExercises
                      ? (isDark
                            ? AppColors.brandLime
                            : AppColors.primaryLimeLight)
                      : (isDark
                            ? AppColors.textMuted
                            : AppColors.textMutedLight),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _buildDomainMissionChip(
                label: 'Creativity',
                color: AppColors.mathYellow,
                isCompleted: domainsToday.contains('CREATIVITY'),
                isDark: isDark,
                onTap: () => context.push(AppRouter.storyBuilderRoute),
              ),
              const SizedBox(width: 8),
              _buildDomainMissionChip(
                label: 'Observation',
                color: AppColors.memoryBlue,
                isCompleted: domainsToday.contains('OBSERVATION'),
                isDark: isDark,
                onTap: () => context.push(AppRouter.spotTheDifferenceRoute),
              ),
              const SizedBox(width: 8),
              _buildDomainMissionChip(
                label: 'Decision',
                color: AppColors.eventOrange,
                isCompleted: domainsToday.contains('DECISION'),
                isDark: isDark,
                onTap: () => context.push(AppRouter.scenarioLabRoute),
              ),
              const SizedBox(width: 8),
              _buildDomainMissionChip(
                label: 'Logic',
                color: AppColors.puzzleGreen,
                isCompleted: domainsToday.contains('LOGIC'),
                isDark: isDark,
                onTap: () => context.push(AppRouter.sequenceMasterRoute),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Daily Missions strip
          Column(
            children: [
              for (var i = 0; i < quests.length; i++) ...[
                _buildDailyMissionRow(context, daily, quests[i], isDark),
                if (i != quests.length - 1) const SizedBox(height: 6),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDailyMissionRow(
    BuildContext context,
    DailyWorkoutService daily,
    DailyQuest quest,
    bool isDark,
  ) {
    final lime = isDark ? AppColors.brandLime : AppColors.primaryLimeLight;
    final muted = isDark ? AppColors.textMuted : AppColors.textMutedLight;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.surfaceContainerLowest
            : AppColors.groundLight,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: quest.isCompleted && !quest.isClaimed
              ? lime.withAlpha(140)
              : (isDark ? AppColors.borderSubtle : AppColors.borderLightClean),
        ),
      ),
      child: Row(
        children: [
          Icon(
            quest.isClaimed
                ? Icons.verified_rounded
                : (quest.isCompleted
                      ? Icons.card_giftcard_rounded
                      : Icons.track_changes_outlined),
            size: 16,
            color: quest.isCompleted ? lime : muted,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  quest.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? AppColors.textPrimary
                        : AppColors.textPrimaryLight,
                  ),
                ),
                Text(
                  '${quest.description} (${quest.currentProgress}/${quest.targetProgress})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 10,
                    color: muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (quest.isClaimed)
            Text(
              'CLAIMED',
              style: GoogleFonts.barlowCondensed(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.accentEmerald,
              ),
            )
          else if (quest.isCompleted)
            FilledButton(
              onPressed: () async {
                SoundService.instance.playRewardSuccess();
                await daily.claimQuestReward(quest.id);
              },
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text('Claim +${quest.xpReward} XP'),
            )
          else
            TextButton(
              onPressed: () => context.push(quest.targetRoute),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text('+${quest.xpReward} XP'),
            ),
        ],
      ),
    );
  }

  /// Guided 3-Stage Daily Brain Circuit playlist.
  Widget _buildDailyCircuitCard(
    BuildContext context,
    DailyWorkoutService daily,
    List<DailyCircuitStage> stages,
    CognitiveAnalyticsData analytics,
    bool isDark,
  ) {
    final lime = isDark ? AppColors.brandLime : AppColors.primaryLimeLight;
    final completedCount = stages.where((s) => s.isCompleted).length;
    final nextStage = stages.where((s) => !s.isCompleted).firstOrNull;
    final allDone = nextStage == null;

    return GymCard(
      padding: const EdgeInsets.all(16),
      borderColor: allDone ? lime.withAlpha(140) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Daily brain circuit',
                      style: GoogleFonts.barlowCondensed(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? AppColors.textPrimary
                            : AppColors.textPrimaryLight,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '3-Stage targeted workout playlist • $completedCount/3 stages completed',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        color: isDark
                            ? AppColors.textSecondary
                            : AppColors.textSecondaryLight,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: lime.withAlpha(isDark ? 28 : 18),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: lime.withAlpha(100)),
                ),
                child: Text(
                  '+${DailyWorkoutService.circuitBonusXp} XP',
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: lime,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 560;
              final tiles = [
                for (final s in stages)
                  _buildCircuitStageTile(context, s, isDark),
              ];
              if (narrow) {
                return Column(
                  children: [
                    for (var i = 0; i < tiles.length; i++) ...[
                      tiles[i],
                      if (i != tiles.length - 1) const SizedBox(height: 8),
                    ],
                  ],
                );
              }
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: tiles[0]),
                    const SizedBox(width: 8),
                    Expanded(child: tiles[1]),
                    const SizedBox(width: 8),
                    Expanded(child: tiles[2]),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          if (!allDone)
            FilledButton(
              onPressed: () {
                SoundService.instance.playNavigation();
                context.push(nextStage.route);
              },
              style: FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, 42),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.play_arrow_rounded, size: 18),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Launch Stage ${nextStage.stageNumber}: ${nextStage.title}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            )
          else if (!daily.isCircuitBonusClaimed)
            FilledButton(
              onPressed: () async {
                SoundService.instance.playLevelUp();
                await daily.claimCircuitBonus(analytics: analytics);
              },
              style: FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, 42),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.bolt_rounded, size: 18),
                  SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Claim +${DailyWorkoutService.circuitBonusXp} XP Circuit Bonus',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            )
          else
            Center(
              child: Text(
                'Daily brain circuit completed (+${DailyWorkoutService.circuitBonusXp} XP claimed)',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.accentEmerald,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCircuitStageTile(
    BuildContext context,
    DailyCircuitStage stage,
    bool isDark,
  ) {
    final gameMeta = GameCatalog.byExerciseType[stage.gameId];
    final accent = gameMeta?.accentColor ?? AppColors.brandLime;

    return InkWell(
      onTap: () => context.push(stage.route),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: stage.isCompleted
              ? AppColors.accentEmerald.withAlpha(isDark ? 22 : 14)
              : (isDark
                    ? AppColors.surfaceContainerLowest
                    : AppColors.groundLight),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: stage.isCompleted
                ? AppColors.accentEmerald.withAlpha(120)
                : (isDark
                      ? AppColors.borderSubtle
                      : AppColors.borderLightClean),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'STAGE ${stage.stageNumber}',
                  style: GoogleFonts.barlowCondensed(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: stage.isCompleted ? AppColors.accentEmerald : accent,
                  ),
                ),
                Icon(
                  stage.isCompleted
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked,
                  size: 14,
                  color: stage.isCompleted
                      ? AppColors.accentEmerald
                      : (isDark
                            ? AppColors.textMuted
                            : AppColors.textMutedLight),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              stage.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.barlowCondensed(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: isDark
                    ? AppColors.textPrimary
                    : AppColors.textPrimaryLight,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              stage.rationale,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 10,
                color: isDark
                    ? AppColors.textSecondary
                    : AppColors.textSecondaryLight,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDomainMissionChip({
    required String label,
    required Color color,
    required bool isCompleted,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          decoration: BoxDecoration(
            color: isCompleted
                ? color.withAlpha(isDark ? 24 : 18)
                : (isDark
                      ? AppColors.surfaceContainerLowest
                      : AppColors.groundLight),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: isCompleted
                  ? color.withAlpha(110)
                  : (isDark
                        ? AppColors.borderSubtle
                        : AppColors.borderLightClean),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isCompleted ? Icons.check_circle : Icons.radio_button_unchecked,
                size: 12,
                color: isCompleted
                    ? color
                    : (isDark ? AppColors.textMuted : AppColors.textMutedLight),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.barlowCondensed(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: isCompleted
                        ? color
                        : (isDark
                              ? AppColors.textSecondary
                              : AppColors.textSecondaryLight),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Discipline filter: sentence case, selection is a surface step plus lime.
  Widget _buildCategoryFilterSection(BuildContext context, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Disciplines',
          style: GoogleFonts.barlowCondensed(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: isDark ? AppColors.textMuted : AppColors.textMutedLight,
          ),
        ),
        const SizedBox(height: 8),
        _buildCategoryFilterTabs(context, isDark),
      ],
    );
  }

  Widget _buildCategoryFilterTabs(BuildContext context, bool isDark) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (label, id) in _categoryTabs) ...[
            _buildCategoryTab(context, label: label, id: id, isDark: isDark),
            if (id != _categoryTabs.last.$2) const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  Widget _buildCategoryTab(
    BuildContext context, {
    required String label,
    required String id,
    required bool isDark,
  }) {
    final isSelected = _selectedCategory == id;

    return InkWell(
      onTap: () {
        setState(() {
          _selectedCategory = id;
        });
      },
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark ? AppColors.surfaceContainerHigh : AppColors.cardLight)
              : (isDark ? AppColors.surfaceContainer : AppColors.cardLight),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected
                ? (isDark
                      ? AppColors.borderDarkStrong
                      : AppColors.borderLightStrong)
                : (isDark
                      ? AppColors.borderSubtle
                      : AppColors.borderLightClean),
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.barlowCondensed(
            fontSize: 13,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected
                ? (isDark ? AppColors.brandLime : AppColors.primaryLimeLight)
                : (isDark
                      ? AppColors.textSecondary
                      : AppColors.textSecondaryLight),
          ),
        ),
      ),
    );
  }

  /// All 6 workout modules from GameCatalog with Personal Best badges.
  Widget _buildWorkoutModulesGrid(BuildContext context, bool isDark) {
    final filtered = _selectedCategory == 'ALL'
        ? GameCatalog.allGames
        : GameCatalog.allGames
              .where((g) => g.category.toUpperCase() == _selectedCategory)
              .toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final twoColumns = constraints.maxWidth >= 600;
        if (!twoColumns) {
          return Column(
            children: [
              for (final mod in filtered)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _buildModuleCard(context, mod, isDark),
                ),
            ],
          );
        }

        final rows = <Widget>[];
        for (int i = 0; i < filtered.length; i += 2) {
          final first = filtered[i];
          final second = i + 1 < filtered.length ? filtered[i + 1] : null;
          rows.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: _buildModuleCard(context, first, isDark)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: second != null
                          ? _buildModuleCard(context, second, isDark)
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        return Column(children: rows);
      },
    );
  }

  Widget _buildModuleCard(
    BuildContext context,
    CognitiveGameMeta mod,
    bool isDark,
  ) {
    return GameShowcaseCard(
      game: mod,
      useActionLabelButton: false,
      bannerHeight: 104,
      onLaunch: () => context.push(mod.route),
    );
  }

  /// Stats grid: Focus Rate, Total XP, Streak, Today's Drills.
  Widget _buildTelemetryGrid(
    BuildContext context,
    UserProfile user,
    DailyWorkoutService daily,
    bool isDark,
  ) {
    final focus = (user.mentalEnergy * 100).toInt();

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildStatCard(
                isDark: isDark,
                label: 'Focus rate',
                value: '$focus%',
                caption: 'Cognitive focus',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildStatCard(
                isDark: isDark,
                label: 'Total XP',
                value: '${user.totalXp}',
                caption: 'Lifetime points',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildStatCard(
                isDark: isDark,
                label: 'Active Streak',
                value: '${user.currentStreak}d',
                caption: 'Best ${user.bestStreak}d',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildStatCard(
                isDark: isDark,
                label: 'Today Drills',
                value: '${daily.completedToday}',
                caption: '${user.totalExercisesCompleted} lifetime',
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStatCard({
    required bool isDark,
    required String label,
    required String value,
    required String caption,
  }) {
    return GymCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11,
              color: isDark ? AppColors.textMuted : AppColors.textMutedLight,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: GoogleFonts.barlowCondensed(
              fontSize: 24,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: isDark
                  ? AppColors.textPrimary
                  : AppColors.textPrimaryLight,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            caption,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11,
              color: isDark ? AppColors.textMuted : AppColors.textMutedLight,
            ),
          ),
        ],
      ),
    );
  }
}
