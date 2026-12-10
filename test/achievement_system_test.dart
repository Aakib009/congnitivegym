import 'package:cognitive_gym/models/sequence_master.dart';
import 'package:cognitive_gym/models/spot_the_difference.dart';
import 'package:cognitive_gym/routes/app_router.dart';
import 'package:cognitive_gym/screens/account_screen.dart';
import 'package:cognitive_gym/screens/achievements_screen.dart';
import 'package:cognitive_gym/services/achievement_service.dart';
import 'package:cognitive_gym/services/database_service.dart';
import 'package:cognitive_gym/services/progress_service.dart';
import 'package:cognitive_gym/utils/app_theme.dart';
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
    AchievementService.instance.resetForTesting();
    await ProgressService.instance.init();
    await ProgressService.instance.resetProgress();
    await AchievementService.instance.init();
  });

  group('AchievementService Core Logic & Persistence Tests', () {
    test('Catalog contains 25 unique achievements with valid metadata', () {
      final all = AchievementService.allAchievements;
      expect(all.length, equals(25));

      final ids = all.map((a) => a.id).toSet();
      expect(ids.length, equals(all.length));

      for (final item in all) {
        expect(item.title, isNotEmpty);
        expect(item.description, isNotEmpty);
        expect(item.emoji, isNotEmpty);
        expect(item.category, isNotEmpty);
        expect(item.unlockCondition, isNotEmpty);
        expect(item.pointsReward, greaterThan(0));
        expect(item.targetProgress, greaterThan(0));
      }
    });

    test('First completion unlocks first_step and prevents duplicate XP rewards', () async {
      expect(AchievementService.instance.isUnlocked('first_step'), isFalse);
      final xpBefore = ProgressService.instance.userProfile.totalXp;

      final exerciseXp = await ProgressService.instance.recordScenarioLabCompletion(
        performanceScore: 80,
        durationSeconds: 15,
        idempotencyKey: 'ach_sys_first_step',
      );

      expect(AchievementService.instance.isUnlocked('first_step'), isTrue);
      expect(AchievementService.instance.getUnlockDate('first_step'), isNotNull);
      expect(
        AchievementService.instance.getUnlockedAchievementIds(),
        completion(contains('first_step')),
      );

      // Total XP should include exercise XP + 50 XP reward for first_step.
      expect(
        ProgressService.instance.userProfile.totalXp,
        equals(xpBefore + exerciseXp + 50),
      );

      // Re-unlocking or re-evaluating does not grant extra XP.
      final xpAfterFirstUnlock = ProgressService.instance.userProfile.totalXp;
      final duplicatePoints = await AchievementService.instance.unlockAchievement(
        'first_step',
      );
      final reEval = await AchievementService.instance.evaluateAchievements();

      expect(duplicatePoints, equals(0));
      expect(reEval.any((a) => a.id == 'first_step'), isFalse);
      expect(
        ProgressService.instance.userProfile.totalXp,
        equals(xpAfterFirstUnlock),
      );
    });

    test('Profile milestone achievements sharp_eye, xp_hunter, rising_star evaluate accurately', () async {
      final base = ProgressService.instance.userProfile.copyWith(
        observationPoints: 49,
        totalXp: 999,
        level: 9,
      );

      expect(AchievementService.instance.getProgress('sharp_eye', base), 49);
      expect(AchievementService.instance.getProgress('xp_hunter', base), 999);
      expect(AchievementService.instance.getProgress('rising_star', base), 9);

      final beforeThreshold = await AchievementService.instance.evaluateAchievements(
        userProfile: base,
      );
      expect(beforeThreshold, isEmpty);
      expect(AchievementService.instance.isUnlocked('sharp_eye'), isFalse);
      expect(AchievementService.instance.isUnlocked('xp_hunter'), isFalse);
      expect(AchievementService.instance.isUnlocked('rising_star'), isFalse);

      final reached = base.copyWith(
        observationPoints: 50,
        totalXp: 1000,
        level: 10,
      );
      final unlocked = await AchievementService.instance.evaluateAchievements(
        userProfile: reached,
      );
      final unlockedIds = unlocked.map((a) => a.id).toSet();

      expect(unlockedIds, containsAll(<String>['sharp_eye', 'xp_hunter', 'rising_star']));
      expect(AchievementService.instance.isUnlocked('sharp_eye'), isTrue);
      expect(AchievementService.instance.isUnlocked('xp_hunter'), isTrue);
      expect(AchievementService.instance.isUnlocked('rising_star'), isTrue);
    });

    test('Game-specific progress unlocks pattern_apprentice and sharp_eyes and persists across restart', () async {
      final emittedIds = <String>[];
      final sub = AchievementService.instance.onAchievementUnlocked.listen(
        (item) => emittedIds.add(item.id),
      );

      await ProgressService.instance.recordSequenceMasterCompletion(
        performanceScore: 85,
        accuracy: 85,
        durationSeconds: 30,
        difficulty: SequenceMasterDifficulty.medium,
        correctAnswers: 8,
        idempotencyKey: 'ach_sys_sm_1',
      );
      await ProgressService.instance.recordSpotTheDifferenceCompletion(
        performanceScore: 90,
        accuracy: 90,
        durationSeconds: 25,
        difficulty: SpotDifferenceDifficulty.easy,
        differencesFound: 10,
        idempotencyKey: 'ach_sys_std_1',
      );

      await Future<void>.delayed(Duration.zero);

      expect(AchievementService.instance.isUnlocked('pattern_apprentice'), isTrue);
      expect(AchievementService.instance.isUnlocked('sharp_eyes'), isTrue);
      expect(emittedIds, containsAll(<String>['pattern_apprentice', 'sharp_eyes']));

      // Simulate restart by resetting in-memory cache and re-initializing.
      AchievementService.instance.resetForTesting();
      expect(AchievementService.instance.isInitialized, isFalse);
      await AchievementService.instance.init();

      expect(AchievementService.instance.isUnlocked('pattern_apprentice'), isTrue);
      expect(AchievementService.instance.isUnlocked('sharp_eyes'), isTrue);
      expect(AchievementService.instance.getProgress('sequence_specialist'), equals(8));

      await sub.cancel();
    });
  });

  group('AchievementsScreen UI & Navigation Tests', () {
    testWidgets('Filter tabs All, Unlocked, and Locked filter achievement cards cleanly', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await AchievementService.instance.unlockAchievement(
        'first_step',
        awardXp: false,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const AchievementsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Achievements'), findsOneWidget);
      expect(find.text('First Step'), findsOneWidget);
      expect(find.text('Sharp-eye'), findsOneWidget);

      // Filter to Unlocked: only First Step should appear (Sharp-eye is locked).
      await tester.tap(find.byKey(const Key('filter_tab_unlocked')));
      await tester.pumpAndSettle();

      expect(find.text('First Step'), findsOneWidget);
      expect(find.text('Sharp-eye'), findsNothing);

      // Filter to Locked: Sharp-eye appears, First Step disappears.
      await tester.tap(find.byKey(const Key('filter_tab_locked')));
      await tester.pumpAndSettle();

      expect(find.text('First Step'), findsNothing);
      expect(find.text('Sharp-eye'), findsOneWidget);

      // Back to All: both appear again.
      await tester.tap(find.byKey(const Key('filter_tab_all')));
      await tester.pumpAndSettle();

      expect(find.text('First Step'), findsOneWidget);
      expect(find.text('Sharp-eye'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('AccountScreen navigates to AchievementsScreen via Explore Achievements', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final router = GoRouter(
        initialLocation: AppRouter.accountRoute,
        routes: [
          GoRoute(
            path: AppRouter.accountRoute,
            builder: (context, state) => const AccountScreen(),
          ),
          GoRoute(
            path: AppRouter.achievementsRoute,
            builder: (context, state) => const AchievementsScreen(),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        MaterialApp.router(
          theme: AppTheme.darkTheme,
          routerConfig: router,
        ),
      );
      await tester.pumpAndSettle();

      final exploreBtn = find.text('Explore Achievements');
      await tester.ensureVisible(exploreBtn);
      await tester.tap(exploreBtn);
      await tester.pumpAndSettle();

      expect(find.byType(AchievementsScreen), findsOneWidget);
      expect(find.byKey(const Key('filter_tab_all')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
