import 'package:cognitive_gym/models/sequence_engine_models.dart';
import 'package:cognitive_gym/screens/sequence_master_screen.dart';
import 'package:cognitive_gym/services/achievement_service.dart';
import 'package:cognitive_gym/services/database_service.dart';
import 'package:cognitive_gym/services/progress_service.dart';
import 'package:cognitive_gym/services/sequence_game_engine.dart';
import 'package:cognitive_gym/services/sequence_stats_service.dart';
import 'package:cognitive_gym/services/theme_service.dart';
import 'package:cognitive_gym/utils/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    DatabaseService.initializeFactory();
    await DatabaseService.resetForTesting(dbPath: inMemoryDatabasePath);
  });

  tearDownAll(() async {
    await DatabaseService.resetForTesting();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await DatabaseService.instance.clearAllAnalyticsEvents();
    await ProgressService.instance.init();
    await ProgressService.instance.resetProgress();
    await AchievementService.instance.init();
    await SequenceStatsService.instance.init();
    await SequenceStatsService.instance.clearStats();
  });

  const viewports = <Size>[
    Size(1440, 900),
    Size(1280, 720),
    Size(1024, 768),
    Size(768, 1024),
    Size(390, 844),
  ];

  Future<void> pumpScreen(
    WidgetTester tester, {
    Size size = const Size(1024, 768),
    AppThemeMode mode = AppThemeMode.light,
    SequenceGameMode initialMode = SequenceGameMode.colorSequence,
    SequenceGameDifficulty initialDifficulty = SequenceGameDifficulty.easy,
    int seed = 42,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.getThemeData(mode),
        home: SequenceMasterScreen(
          key: ValueKey('${initialMode.id}_${initialDifficulty.id}_$seed'),
          initialMode: initialMode,
          initialGameDifficulty: initialDifficulty,
          randomSeed: seed,
          prepareDurationOverride: const Duration(milliseconds: 50),
          feedbackDurationOverride: const Duration(milliseconds: 50),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Watches playback highlights from widget tree during [showing] phase and
  /// returns the exact sequence of flashed tile IDs in presentation order!
  Future<List<int>> observeFlashedSequenceAndWaitForInput(
    WidgetTester tester,
  ) async {
    final observed = <int>[];
    var guard = 0;

    // Poll widget tree cleanly at fine 40ms steps without knowing internals!
    bool awaitingInput() =>
        find.textContaining('Tap BACKWARDS').evaluate().isNotEmpty ||
        find.textContaining('Repeat exact sequence').evaluate().isNotEmpty;

    while (!awaitingInput() && guard < 250) {
      await tester.pump(const Duration(milliseconds: 40));
      guard++;

      // Check headline "Watch the sequence (step / len)"
      final headlineFinder = find.byKey(
        const ValueKey('sequence-phase-headline'),
      );
      if (headlineFinder.evaluate().isNotEmpty) {
        final text = tester.widget<Text>(headlineFinder).data ?? '';
        final match = RegExp(
          r'Watch the sequence \((\d+) / (\d+)\)',
        ).firstMatch(text);
        if (match != null) {
          final step = int.parse(match.group(1)!);
          if (observed.length < step) {
            // Identify which tile is currently highlighted at 1.04 scale!
            for (var tileId = 0; tileId < 9; tileId++) {
              final tileFinder = find.byKey(ValueKey('seq-tile-$tileId'));
              if (tileFinder.evaluate().isEmpty) continue;
              final scaleFinder = find.descendant(
                of: tileFinder,
                matching: find.byType(AnimatedScale),
              );
              if (scaleFinder.evaluate().isNotEmpty) {
                final scale = tester.widget<AnimatedScale>(scaleFinder.first);
                if (scale.scale > 1.01) {
                  observed.add(tileId);
                  break;
                }
              }
            }
          }
        }
      }
    }
    expect(awaitingInput(), isTrue);
    return observed;
  }

  Future<void> tapTile(WidgetTester tester, int tileId) async {
    final finder = find.byKey(ValueKey('seq-tile-$tileId'));
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await tester.pump(const Duration(milliseconds: 20));
  }

  group('Sequence Master Rebuild — UI & Gameplay Tests', () {
    testWidgets(
      'dashboard navigates cleanly through Mode Selection (all 5 modes) and Difficulty Selection (all 4 tiers)',
      (tester) async {
        await pumpScreen(tester);

        expect(
          find.byKey(const ValueKey('sequence-dashboard-view')),
          findsOneWidget,
        );
        expect(find.text('SEQUENCE MASTER'), findsOneWidget);

        // Navigate to Mode Selection
        await tester.tap(find.byKey(const ValueKey('sequence-modes-button')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('sequence-mode-select-view')),
          findsOneWidget,
        );
        for (final mode in SequenceGameMode.values) {
          expect(
            find.byKey(ValueKey('sequence-mode-${mode.id}')),
            findsOneWidget,
          );
        }

        // Select Reverse Recall
        final reverseCard = find.byKey(
          const ValueKey('sequence-mode-reverse_recall'),
        );
        await tester.ensureVisible(reverseCard);
        await tester.tap(reverseCard);
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('sequence-mode-continue-button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('sequence-difficulty-select-view')),
          findsOneWidget,
        );
        for (final diff in SequenceGameDifficulty.values) {
          expect(
            find.byKey(ValueKey('sequence-difficulty-${diff.id}')),
            findsOneWidget,
          );
        }

        // Select Expert tier
        final expertCard = find.byKey(
          const ValueKey('sequence-difficulty-expert'),
        );
        await tester.ensureVisible(expertCard);
        await tester.tap(expertCard);
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('sequence-difficulty-start-button')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));

        expect(find.text('Reverse Recall'), findsOneWidget);
        expect(find.text('REVERSE'), findsOneWidget);
        expect(find.textContaining('Round 1 of 8'), findsOneWidget);
      },
    );

    testWidgets(
      'completes full Color Sequence session, awards XP & achievements once, displays 8 metrics, and updates Statistics',
      (tester) async {
        await pumpScreen(
          tester,
          initialMode: SequenceGameMode.colorSequence,
          initialDifficulty: SequenceGameDifficulty.easy,
          seed: 77,
        );
        final initialXp = ProgressService.instance.userProfile.totalXp;

        // Predict expected sequences cleanly using seeded Reference Engine
        final refEngine = SequenceGameEngine(
          initialMode: SequenceGameMode.colorSequence,
          initialDifficulty: SequenceGameDifficulty.easy,
          seed: 77,
        );
        addTearDown(refEngine.dispose);

        await tester.tap(find.byKey(const ValueKey('sequence-start-button')));
        await tester.pump();

        for (var round = 0; round < 5; round++) {
          final observed = await observeFlashedSequenceAndWaitForInput(tester);
          final len = observed.length;
          final expected = refEngine.generateSequence(
            length: len,
            tileCount: 6,
          );
          expect(observed, equals(expected));

          for (final id in observed) {
            await tapTile(tester, id);
          }
          // Let round feedback timer finish
          await tester.pump(const Duration(milliseconds: 100));
        }
        await tester.pumpAndSettle();

        // Results view & 8 metrics assertions
        expect(
          find.byKey(const ValueKey('sequence-results-view')),
          findsOneWidget,
        );
        expect(find.text('Session Complete'), findsOneWidget);
        expect(find.text('Highest Sequence'), findsOneWidget);
        expect(find.text('Correct Answers'), findsOneWidget);
        expect(find.text('Incorrect Answers'), findsOneWidget);
        expect(find.text('Accuracy'), findsOneWidget);
        expect(find.text('Avg Response'), findsOneWidget);
        expect(find.text('Total Score'), findsOneWidget);
        expect(find.text('Duration'), findsOneWidget);
        expect(find.text('Best Streak'), findsOneWidget);
        expect(find.text('5 / 5'), findsOneWidget);
        expect(find.text('100%'), findsOneWidget);

        // Verify XP, logic points & Pattern Apprentice unlocked
        expect(
          ProgressService.instance.userProfile.totalXp,
          greaterThanOrEqualTo(initialXp + 45), // 20 exercise + 25 achievement
        );
        expect(
          AchievementService.instance.isUnlocked('pattern_apprentice'),
          isTrue,
        );
        expect(
          AchievementService.instance.getProgress('sequence_specialist'),
          equals(5),
        );

        // Verify Achievement SnackBar displayed, dismiss it cleanly, then open Statistics
        expect(find.textContaining('Pattern Apprentice'), findsWidgets);
        ScaffoldMessenger.of(
          tester.element(find.byKey(const ValueKey('sequence-results-view'))),
        ).hideCurrentSnackBar();
        await tester.pumpAndSettle();

        final statsBtn = find.byKey(
          const ValueKey('sequence-results-stats-button'),
        );
        await tester.ensureVisible(statsBtn);
        await tester.tap(statsBtn);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('sequence-stats-view')),
          findsOneWidget,
        );
        expect(find.text('Mode Mastery Breakdown'), findsOneWidget);
        expect(find.text('Recent Sessions'), findsOneWidget);
      },
    );

    testWidgets(
      'pause modal suspends gameplay cleanly and supports Resume, Restart, and Exit',
      (tester) async {
        await pumpScreen(tester);
        await tester.tap(find.byKey(const ValueKey('sequence-start-button')));
        await observeFlashedSequenceAndWaitForInput(tester);

        // Tap Pause button
        await tester.tap(find.byKey(const ValueKey('sequence-pause-button')));
        await tester.pumpAndSettle();
        expect(find.text('Color Sequence Paused'), findsOneWidget);
        expect(find.text('Resume'), findsOneWidget);
        expect(find.text('Restart Run'), findsOneWidget);
        expect(find.text('Quit to Games'), findsOneWidget);

        // Resume restores gameplay
        await tester.tap(find.text('Resume'));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('seq-tile-0')), findsOneWidget);

        // App lifecycle pause + resume opens pause dialog cleanly
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();
        expect(find.text('Color Sequence Paused'), findsOneWidget);

        // Quit returns to Dashboard
        await tester.tap(find.text('Quit to Games'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('sequence-dashboard-view')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Number Recall, Shape Sequence, Reverse Recall & Speed Challenge all render interactive tiles cleanly',
      (tester) async {
        for (final mode in SequenceGameMode.values) {
          await pumpScreen(tester, initialMode: mode);
          await tester.tap(find.byKey(const ValueKey('sequence-start-button')));
          await observeFlashedSequenceAndWaitForInput(tester);
          for (var i = 0; i < mode.tileCount; i++) {
            expect(find.byKey(ValueKey('seq-tile-$i')), findsOneWidget);
          }
          // Exit via pause -> quit cleanly so no pending timers leak
          await tester.tap(find.byKey(const ValueKey('sequence-pause-button')));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Quit to Games'));
          await tester.pumpAndSettle();
        }
      },
    );

    testWidgets(
      'router navigation back to games works cleanly from dashboard',
      (tester) async {
        tester.view.physicalSize = const Size(1024, 768);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final router = GoRouter(
          routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => context.push('/sequence-master'),
                    child: const Text('Open sequence master'),
                  ),
                ),
              ),
            ),
            GoRoute(
              path: '/sequence-master',
              builder: (context, state) => const SequenceMasterScreen(
                randomSeed: 42,
                prepareDurationOverride: Duration(milliseconds: 50),
                feedbackDurationOverride: Duration(milliseconds: 50),
              ),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          MaterialApp.router(routerConfig: router, theme: AppTheme.lightTheme),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Open sequence master'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('sequence-dashboard-view')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const ValueKey('sequence-back-button')));
        await tester.pumpAndSettle();
        expect(find.text('Open sequence master'), findsOneWidget);
      },
    );

    for (final size in viewports) {
      for (final mode in [AppThemeMode.light, AppThemeMode.dark]) {
        testWidgets(
          'renders dashboard and gameplay without overflow at '
          '${size.width.toInt()}x${size.height.toInt()} in ${mode.name} theme',
          (tester) async {
            await pumpScreen(
              tester,
              size: size,
              mode: mode,
              initialMode: SequenceGameMode.numberRecall,
            );
            expect(tester.takeException(), isNull);

            await tester.tap(
              find.byKey(const ValueKey('sequence-start-button')),
            );
            await observeFlashedSequenceAndWaitForInput(tester);
            expect(tester.takeException(), isNull);
            for (var i = 0; i < 9; i++) {
              expect(find.byKey(ValueKey('seq-tile-$i')), findsOneWidget);
            }

            // Pause & quit to clean timers cleanly
            await tester.tap(
              find.byKey(const ValueKey('sequence-pause-button')),
            );
            await tester.pumpAndSettle();
            await tester.tap(find.text('Quit to Games'));
            await tester.pumpAndSettle();
          },
        );
      }
    }
  });
}
