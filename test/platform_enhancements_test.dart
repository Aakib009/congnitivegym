import 'dart:math';

import 'package:cognitive_gym/constants/game_catalog.dart';
import 'package:cognitive_gym/models/cognitive_analytics_model.dart';
import 'package:cognitive_gym/models/sequence_master.dart';
import 'package:cognitive_gym/models/spot_the_difference.dart';
import 'package:cognitive_gym/models/user_profile.dart';
import 'package:cognitive_gym/routes/app_router.dart';
import 'package:cognitive_gym/screens/analytics_screen.dart';
import 'package:cognitive_gym/screens/home_screen.dart';
import 'package:cognitive_gym/screens/sequence_master_screen.dart';
import 'package:cognitive_gym/services/achievement_service.dart';
import 'package:cognitive_gym/services/analytics_service.dart';
import 'package:cognitive_gym/services/auth_service.dart';
import 'package:cognitive_gym/services/daily_workout_service.dart';
import 'package:cognitive_gym/services/database_service.dart';
import 'package:cognitive_gym/services/personal_best_service.dart';
import 'package:cognitive_gym/services/progress_service.dart';
import 'package:cognitive_gym/services/sequence_master_service.dart';
import 'package:cognitive_gym/services/sound_service.dart';
import 'package:cognitive_gym/utils/app_theme.dart';
import 'package:cognitive_gym/widgets/cognitive_index_gauge.dart';
import 'package:cognitive_gym/widgets/game_showcase_card.dart';
import 'package:cognitive_gym/widgets/quick_warmup_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await DatabaseService.resetForTesting(dbPath: inMemoryDatabasePath);
  });

  tearDownAll(() async {
    await DatabaseService.resetForTesting();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await DatabaseService.instance.clearAllUsers();
    await AuthService.instance.initialize();
    AchievementService.instance.resetForTesting();
    await ProgressService.instance.init();
    await ProgressService.instance.resetProgress();
    await AchievementService.instance.init();
    DailyWorkoutService.instance.resetOnLogout();
    PersonalBestService.instance.resetOnLogout();
  });

  group('DailyWorkoutService Unit Tests', () {
    test(
      '3-stage circuit generation, completion, and idempotent +50 XP bonus',
      () async {
        final day = DateTime(2026, 6, 15, 10, 30);
        await DailyWorkoutService.instance.init(
          userId: 'usr_circuit',
          now: day,
        );

        final circuit = DailyWorkoutService.instance.getDailyCircuit(now: day);
        expect(circuit.length, equals(3));
        expect(circuit.map((s) => s.gameId).toSet().length, equals(3));
        expect(circuit.every((s) => !s.isCompleted), isTrue);

        // Cannot claim before completing all 3 stages.
        final prematureBonus = await DailyWorkoutService.instance
            .claimCircuitBonus(now: day);
        expect(prematureBonus, equals(0));

        for (final stage in circuit) {
          await DailyWorkoutService.instance.recordExerciseCompleted(
            exerciseType: stage.gameId,
            performanceScore: 88,
            now: day,
          );
        }

        final updatedCircuit = DailyWorkoutService.instance.getDailyCircuit(
          now: day,
        );
        expect(updatedCircuit.every((s) => s.isCompleted), isTrue);

        final xpBefore = ProgressService.instance.userProfile.totalXp;
        final awarded = await DailyWorkoutService.instance.claimCircuitBonus(
          now: day,
        );
        expect(awarded, equals(DailyWorkoutService.circuitBonusXp));
        expect(awarded, equals(50));
        expect(
          ProgressService.instance.userProfile.totalXp,
          equals(xpBefore + 50),
        );
        expect(DailyWorkoutService.instance.isCircuitBonusClaimed, isTrue);

        // Re-claiming on the same day must be idempotent.
        final secondClaim = await DailyWorkoutService.instance
            .claimCircuitBonus(now: day);
        expect(secondClaim, equals(0));
        expect(
          ProgressService.instance.userProfile.totalXp,
          equals(xpBefore + 50),
        );
      },
    );

    test(
      'Daily quests track progress, claim once per day, and isolate across day rollover',
      () async {
        final day1 = DateTime(2026, 6, 15, 18, 0);
        final day2 = DateTime(2026, 6, 16, 8, 0);

        await DailyWorkoutService.instance.init(
          userId: 'usr_quests',
          now: day1,
        );
        await DailyWorkoutService.instance.recordExerciseCompleted(
          exerciseType: 'sequence_master',
          performanceScore: 92,
          now: day1,
        );
        await DailyWorkoutService.instance.recordExerciseCompleted(
          exerciseType: 'spot_the_difference',
          performanceScore: 84,
          now: day1,
        );

        final questsDay1 = DailyWorkoutService.instance.getDailyQuests();
        final doubleSession = questsDay1.firstWhere(
          (q) => q.id == 'daily_pair',
        );
        final highPrecision = questsDay1.firstWhere(
          (q) => q.id == 'precision_focus',
        );
        final domainExplorer = questsDay1.firstWhere(
          (q) => q.id == 'domain_explorer',
        );

        expect(doubleSession.isCompleted, isTrue);
        expect(highPrecision.isCompleted, isTrue);
        expect(domainExplorer.isCompleted, isFalse);

        final xpBefore = ProgressService.instance.userProfile.totalXp;
        final reward = await DailyWorkoutService.instance.claimQuestReward(
          'daily_pair',
          now: day1,
        );
        expect(reward, equals(20));
        expect(
          ProgressService.instance.userProfile.totalXp,
          equals(xpBefore + 20),
        );

        // Claiming same quest again yields 0; unclaimed incomplete quest yields 0.
        expect(
          await DailyWorkoutService.instance.claimQuestReward(
            'daily_pair',
            now: day1,
          ),
          equals(0),
        );
        expect(
          await DailyWorkoutService.instance.claimQuestReward(
            'domain_explorer',
            now: day1,
          ),
          equals(0),
        );

        // Rolling into next calendar day resets daily quest counters cleanly.
        await DailyWorkoutService.instance.init(
          userId: 'usr_quests',
          now: day2,
        );
        expect(DailyWorkoutService.instance.completedToday, equals(0));
        final questsDay2 = DailyWorkoutService.instance.getDailyQuests();
        expect(
          questsDay2.every((q) => q.currentProgress == 0 && !q.isClaimed),
          isTrue,
        );
      },
    );

    test(
      'computeCognitiveRating scales 0..1000 with accurate tiers, midnight countdown, and notifications',
      () async {
        final emptyRating = DailyWorkoutService.computeCognitiveRating(
          user: UserProfile.mock().copyWith(totalExercisesCompleted: 0),
          analytics: CognitiveAnalyticsData.empty(AnalyticsTimeRange.sevenDays),
        );
        expect(emptyRating.rating, equals(0));
        expect(emptyRating.tierLabel, equals('Unranked'));

        final peakAnalytics = CognitiveAnalyticsData(
          timeRange: AnalyticsTimeRange.thirtyDays,
          rawEvents: const [],
          skillMetrics: const SkillMetrics(
            criticalThinking: 92,
            memory: 90,
            observation: 95,
            creativity: 88,
            decisionMaking: 91,
          ),
          xpTrend: const [],
          exerciseBreakdown: const ExerciseCountBreakdown(
            storyBuilder: 5,
            observationChallenge: 5,
            sequenceMaster: 5,
            spotTheDifference: 5,
            scenarioLab: 5,
            debateArena: 5,
          ),
          totalXpEarned: 1500,
          totalExercisesCompleted: 30,
          averageScore: 0.92,
          averageAccuracy: 0.92,
          totalDurationMinutes: 45,
          strongestSkill: 'Observation',
          weakestSkill: 'Creativity',
          mostPracticedExercise: 'Sequence Master',
          performanceRecommendation: 'Keep training.',
        );
        final apexUser = UserProfile.mock().copyWith(
          currentStreak: 14,
          totalExercisesCompleted: 30,
        );

        final apexRating = DailyWorkoutService.computeCognitiveRating(
          user: apexUser,
          analytics: peakAnalytics,
        );
        expect(apexRating.rating, inInclusiveRange(800, 1000));
        expect(apexRating.tierLabel, equals('Apex'));
        expect(apexRating.recommendedGameId, equals('CREATIVITY'));

        // Check midnight countdown formatting.
        final formatted = DailyWorkoutService.formatTimeUntilMidnight(
          DateTime(2026, 6, 15, 22, 15),
        );
        expect(formatted, equals('01h 45m'));

        // Check notifications reflect active player context.
        await DailyWorkoutService.instance.init(userId: 'usr_notif');
        final notifs = DailyWorkoutService.instance.buildNotifications(
          user: apexUser,
          analytics: peakAnalytics,
        );
        expect(notifs, isNotEmpty);
        expect(
          notifs.any((n) => n.id.startsWith('notif_circuit_stage_')),
          isTrue,
        );
        expect(notifs.any((n) => n.id == 'notif_achievements'), isTrue);
      },
    );
  });

  group('PersonalBestService Unit Tests', () {
    test(
      'Tracks scores, combos, fastest time, Blitz records, cleared IDs, and isolates on logout',
      () async {
        await PersonalBestService.instance.init();

        final first = await PersonalBestService.instance.recordOutcome(
          exerciseType: 'sequence_master',
          score: 75,
          accuracy: 75,
          combo: 3,
          durationSeconds: 45,
          blitzScore: 120,
          clearedSubId: 'seq_1',
        );
        expect(first.current.playCount, equals(1));
        expect(first.current.bestScore, equals(75));
        expect(first.current.bestCombo, equals(3));
        expect(first.current.fastestSeconds, equals(45));
        expect(first.current.bestBlitzScore, equals(120));
        expect(first.isNewBlitzRecord, isTrue);
        // First score doesn't mark isNewBestScore since there was no prior record.
        expect(first.isNewBestScore, isFalse);

        final second = await PersonalBestService.instance.recordOutcome(
          exerciseType: 'sequence_master',
          score: 94,
          accuracy: 95,
          combo: 6,
          durationSeconds: 30,
          blitzScore: 210,
          clearedSubId: 'seq_2',
        );
        expect(second.isNewBestScore, isTrue);
        expect(second.isNewBestAccuracy, isTrue);
        expect(second.isNewBestCombo, isTrue);
        expect(second.isNewFastestTime, isTrue);
        expect(second.isNewBlitzRecord, isTrue);
        expect(
          second.current.clearedSubIds,
          equals(<String>['seq_1', 'seq_2']),
        );
        expect(second.current.fastestSeconds, equals(30));

        // Logout clears in-memory state immediately.
        PersonalBestService.instance.resetOnLogout();
        expect(
          PersonalBestService.instance.getRecord('sequence_master').playCount,
          equals(0),
        );

        // Re-init as guest restores persisted guest records.
        await PersonalBestService.instance.init();
        expect(
          PersonalBestService.instance
              .getRecord('sequence_master')
              .bestBlitzScore,
          equals(210),
        );

        // Separate signed-in account starts isolated from guest records.
        await PersonalBestService.instance.init(userId: 'other_account');
        expect(
          PersonalBestService.instance
              .getRecord('sequence_master')
              .bestBlitzScore,
          equals(0),
        );
      },
    );
  });

  group('SequenceMasterService Procedural Generator Tests', () {
    test(
      'Generates valid questions across all categories and difficulties with 4 unique options',
      () {
        final rng = Random(2026);
        for (final category in SequenceCategory.values) {
          for (final difficulty in SequenceMasterDifficulty.values) {
            final q = SequenceMasterService.generateProceduralQuestion(
              difficulty: difficulty,
              category: category,
              random: rng,
              sequenceIndex: 1,
            );
            final expectedBlanks = difficulty == SequenceMasterDifficulty.hard
                ? 2
                : 1;
            expect(q.category, equals(category));
            expect(q.difficulty, equals(difficulty));
            expect(q.blankCount, equals(expectedBlanks));
            expect(q.options.length, equals(4));
            expect(q.options.toSet().length, equals(4));
            expect(q.options.contains(q.correctAnswer), isTrue);
            expect(q.explanation, isNotEmpty);
          }
        }
      },
    );
  });

  group('Platform UI & Gameplay Integration Widget Tests', () {
    const viewports = <Size>[
      Size(1440, 900),
      Size(1280, 720),
      Size(1024, 768),
      Size(768, 1024),
      Size(390, 844),
    ];

    for (final size in viewports) {
      for (final isDark in [true, false]) {
        testWidgets(
          'HomeScreen renders all 6 modules without overflow at ${size.width.toInt()}x${size.height.toInt()} (${isDark ? 'dark' : 'light'})',
          (WidgetTester tester) async {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(() {
              tester.view.resetPhysicalSize();
              tester.view.resetDevicePixelRatio();
            });

            await tester.pumpWidget(
              MaterialApp(
                theme: isDark ? AppTheme.darkTheme : AppTheme.lightTheme,
                home: const HomeScreen(),
              ),
            );
            await tester.pumpAndSettle();

            expect(find.text('Live brain pulse'), findsNothing);
            expect(find.text('Daily challenges'), findsOneWidget);
            expect(find.text('Daily brain circuit'), findsOneWidget);
            expect(find.text('COGNITIVE INDEX'), findsOneWidget);
            expect(find.byType(CognitiveIndexGauge), findsOneWidget);
            expect(find.byType(GameShowcaseCard), findsNWidgets(6));
            expect(find.text('All'), findsOneWidget);
            for (final game in GameCatalog.allGames) {
              expect(find.text(game.title), findsWidgets);
            }
            expect(tester.takeException(), isNull);
          },
        );
      }
    }

    testWidgets(
      'AnalyticsScreen renders Cognitive Index, 6-game chart, and Recent session history',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.runAsync(() async {
          await ProgressService.instance.recordSequenceMasterCompletion(
            performanceScore: 88,
            accuracy: 90,
            durationSeconds: 32,
            difficulty: SequenceMasterDifficulty.medium,
            correctAnswers: 9,
            idempotencyKey: 'analytics_ui_sm_1',
          );
          await ProgressService.instance.recordSpotTheDifferenceCompletion(
            performanceScore: 92,
            accuracy: 92,
            durationSeconds: 28,
            difficulty: SpotDifferenceDifficulty.easy,
            differencesFound: 5,
            idempotencyKey: 'analytics_ui_std_1',
          );
        });

        await tester.pumpWidget(
          MaterialApp(theme: AppTheme.darkTheme, home: const AnalyticsScreen()),
        );
        await tester.pump();
        await tester.runAsync(() => AnalyticsService.instance.loadAnalytics());
        await tester.pumpAndSettle();

        expect(find.textContaining('Index: '), findsOneWidget);
        expect(find.text('Recent session history'), findsOneWidget);
        expect(find.text('Spot'), findsOneWidget);
        expect(find.textContaining('Train '), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'SequenceMasterScreen launches Speed Challenge and supports Pause/Resume/Restart/Exit',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1024, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final router = GoRouter(
          initialLocation: AppRouter.sequenceMasterRoute,
          routes: [
            GoRoute(
              path: AppRouter.sequenceMasterRoute,
              builder: (context, state) => const SequenceMasterScreen(),
            ),
            GoRoute(
              path: AppRouter.gamesRoute,
              builder: (context, state) => const Scaffold(
                body: Center(child: Text('Games Route Destination')),
              ),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          MaterialApp.router(theme: AppTheme.darkTheme, routerConfig: router),
        );
        await tester.pumpAndSettle();

        // Open Mode Selection and choose Speed Challenge
        await tester.tap(find.byKey(const ValueKey('sequence-modes-button')));
        await tester.pumpAndSettle();

        final speedMode = find.byKey(
          const ValueKey('sequence-mode-speed_challenge'),
        );
        await tester.ensureVisible(speedMode);
        await tester.tap(speedMode);
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('sequence-mode-continue-button')),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('sequence-difficulty-start-button')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('Speed Challenge'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('sequence-pause-button')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const ValueKey('sequence-pause-button')));
        await tester.pumpAndSettle();

        expect(find.text('Speed Challenge Paused'), findsOneWidget);
        expect(find.text('Resume'), findsOneWidget);
        expect(find.text('Restart Run'), findsOneWidget);
        expect(find.text('Quit to Games'), findsOneWidget);

        await tester.tap(find.text('Resume'));
        await tester.pumpAndSettle();
        expect(find.text('Speed Challenge'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('sequence-pause-button')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Restart Run'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Speed Challenge'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('sequence-pause-button')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Quit to Games'));
        await tester.pumpAndSettle();

        expect(find.text('Games Route Destination'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'QuickPatternWarmupCard solves puzzles interactively and awards XP safely',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.darkTheme,
            home: const Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: QuickPatternWarmupCard(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Live brain pulse'), findsOneWidget);
        expect(find.text('Full Arena →'), findsOneWidget);

        // Tap any option card inside QuickPatternWarmupCard and verify smooth resolution + cleanup.
        final answerFinder = find.descendant(
          of: find.byType(QuickPatternWarmupCard),
          matching: find.byType(GestureDetector),
        );
        expect(answerFinder, findsWidgets);

        final rng = Random(42);
        final expectedFirst = SequenceMasterService.generateProceduralQuestion(
          difficulty: SequenceMasterDifficulty.easy,
          random: rng,
          sequenceIndex: 1,
        );
        final correctIdx = expectedFirst.options.indexOf(
          expectedFirst.correctAnswer,
        );
        expect(correctIdx, greaterThanOrEqualTo(0));
        final xpBefore = ProgressService.instance.userProfile.totalXp;

        await tester.tap(find.byKey(ValueKey('warmup-option-$correctIdx')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('STREAK 1x'), findsOneWidget);
        expect(
          ProgressService.instance.userProfile.totalXp,
          equals(xpBefore + 5),
        );

        // Advance past auto-next timer cleanly so no pending timers remain.
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    test(
      'SoundService kinetic audio cues execute cleanly without errors',
      () async {
        SoundService.instance.isSoundEnabled = false;
        await SoundService.instance.playComboHit(1);
        await SoundService.instance.playComboHit(4);
        await SoundService.instance.playErrorBuzz();
        await SoundService.instance.playTimerTickUrgent();
        await SoundService.instance.playPersonalBestFanfare();
        SoundService.instance.isSoundEnabled = true;
      },
    );
  });
}
