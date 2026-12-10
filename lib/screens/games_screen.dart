import 'dart:math';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../constants/game_catalog.dart';
import '../services/analytics_service.dart';
import '../services/personal_best_service.dart';
import '../services/sound_service.dart';
import '../utils/app_colors.dart';
import '../widgets/game_showcase_card.dart';
import '../widgets/gym_card.dart';

/// Centralized game library screen where users can explore and launch all
/// major cognitive-training games and activities.
class GamesScreen extends StatefulWidget {
  const GamesScreen({super.key});

  @override
  State<GamesScreen> createState() => _GamesScreenState();
}

class _GamesScreenState extends State<GamesScreen> {
  String _selectedCategory = 'All';

  static const List<String> _categories = [
    'All',
    'Observation',
    'Decision',
    'Creativity',
    'Logic',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final filteredGames = _selectedCategory == 'All'
        ? GameCatalog.allGames
        : GameCatalog.allGames
            .where((g) => g.category == _selectedCategory)
            .toList();

    final canvasColor = isDark
        ? AppColors.pageBackground
        : AppColors.groundLight;

    return Scaffold(
      backgroundColor: canvasColor,
      appBar: AppBar(
        backgroundColor: isDark
            ? AppColors.darkSurface
            : AppColors.surfaceLightClean,
        elevation: 0,
        scrolledUnderElevation: 1,
        leading: Navigator.of(context).canPop()
            ? IconButton(
                icon: Icon(
                  Icons.arrow_back_rounded,
                  color: isDark
                      ? AppColors.textPrimary
                      : AppColors.textPrimaryLight,
                ),
                onPressed: () {
                  SoundService.instance.playPop();
                  Navigator.of(context).pop();
                },
              )
            : null,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color:
                    (isDark ? AppColors.brandLime : AppColors.primaryLimeLight)
                        .withAlpha(isDark ? 40 : 25),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.sports_esports_rounded,
                size: 20,
                color: isDark
                    ? AppColors.brandLime
                    : AppColors.primaryLimeLight,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              'Games',
              style: GoogleFonts.spaceGrotesk(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: isDark
                    ? AppColors.textPrimary
                    : AppColors.textPrimaryLight,
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([
            PersonalBestService.instance,
            AnalyticsService.instance,
          ]),
          builder: (context, _) {
            return LayoutBuilder(
              builder: (context, constraints) {
                final isMultiColumn = constraints.maxWidth >= 720;

                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 960),
                    child: ListView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 20,
                      ),
                      children: [
                        // 1. Arcade Quick-Launch Bar
                        _buildQuickPlayStrip(context, isDark),
                        const SizedBox(height: 16),

                        // 2. Category Filter Row
                        _buildCategoryFilterRow(isDark),
                        const SizedBox(height: 20),

                        // 3. Responsive Games Library Grid / List
                        if (isMultiColumn)
                          _buildMultiColumnLayout(
                            context,
                            filteredGames,
                            isDark,
                          )
                        else
                          _buildSingleColumnLayout(
                            context,
                            filteredGames,
                            isDark,
                          ),

                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildQuickPlayStrip(BuildContext context, bool isDark) {
    final lime = isDark ? AppColors.brandLime : AppColors.primaryLimeLight;
    final weakest = AnalyticsService.instance.analyticsData.weakestSkill;
    final targetMeta = weakest != 'None'
        ? GameCatalog.gameForSkill(weakest)
        : GameCatalog.byExerciseType['sequence_master']!;

    return GymCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Wrap(
        spacing: 10,
        runSpacing: 8,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.bolt_rounded, size: 18, color: lime),
              const SizedBox(width: 6),
              Text(
                'QUICK PLAY ARENA',
                style: GoogleFonts.barlowCondensed(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                  color: isDark
                      ? AppColors.textPrimary
                      : AppColors.textPrimaryLight,
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              OutlinedButton.icon(
                onPressed: () {
                  SoundService.instance.playNavigation();
                  final pool = GameCatalog.allGames;
                  final pick = pool[Random().nextInt(pool.length)];
                  context.push(pick.route);
                },
                icon: const Icon(Icons.shuffle_rounded, size: 15),
                label: const Text('Random Drill'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
              FilledButton.icon(
                onPressed: () {
                  SoundService.instance.playNavigation();
                  context.push(targetMeta.route);
                },
                icon: Icon(targetMeta.icon, size: 15),
                label: Text(
                  weakest != 'None'
                      ? 'Boost $weakest'
                      : 'Featured: ${targetMeta.title}',
                ),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Category filter pills matching the application's clean design.
  Widget _buildCategoryFilterRow(bool isDark) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: _categories.map((category) {
          final isSelected = _selectedCategory == category;
          final activeColor = isDark
              ? AppColors.brandLime
              : AppColors.primaryLimeLight;

          return Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: InkWell(
              onTap: () {
                SoundService.instance.playTap();
                setState(() {
                  _selectedCategory = category;
                });
              },
              borderRadius: BorderRadius.circular(20),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? (isDark
                            ? AppColors.brandLime.withAlpha(35)
                            : AppColors.primaryLimeLight.withAlpha(25))
                      : (isDark
                            ? AppColors.surfaceContainerLowest
                            : Colors.white),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isSelected
                        ? activeColor
                        : (isDark
                              ? AppColors.borderDark
                              : const Color(0xFFD6DEE7)),
                    width: isSelected ? 1.4 : 1.0,
                  ),
                ),
                child: Text(
                  category,
                  style: GoogleFonts.barlowCondensed(
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    letterSpacing: 0.2,
                    color: isSelected
                        ? activeColor
                        : (isDark
                              ? AppColors.textSecondaryDark
                              : AppColors.textSecondaryLight),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  /// Multi-column layout (2 columns) for tablet & desktop viewports.
  Widget _buildMultiColumnLayout(
    BuildContext context,
    List<CognitiveGameMeta> games,
    bool isDark,
  ) {
    final rows = <Widget>[];
    for (int i = 0; i < games.length; i += 2) {
      final game1 = games[i];
      final game2 = i + 1 < games.length ? games[i + 1] : null;

      rows.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: GameShowcaseCard(
                    game: game1,
                    bannerHeight: 118,
                    onLaunch: () => context.push(game1.route),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: game2 != null
                      ? GameShowcaseCard(
                          game: game2,
                          bannerHeight: 118,
                          onLaunch: () => context.push(game2.route),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(children: rows);
  }

  /// Single-column layout for mobile-sized layouts.
  Widget _buildSingleColumnLayout(
    BuildContext context,
    List<CognitiveGameMeta> games,
    bool isDark,
  ) {
    return Column(
      children: games.map((game) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: GameShowcaseCard(
            game: game,
            bannerHeight: 118,
            onLaunch: () => context.push(game.route),
          ),
        );
      }).toList(),
    );
  }
}
