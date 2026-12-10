import 'package:cognitive_gym/models/spot_the_difference.dart';
import 'package:cognitive_gym/screens/spot_the_difference_screen.dart';
import 'package:cognitive_gym/services/database_service.dart';
import 'package:cognitive_gym/services/progress_service.dart';
import 'package:cognitive_gym/services/spot_the_difference_service.dart';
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
    SpotDifferenceDifficulty? difficulty,
    String? challengeId,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.getThemeData(mode),
        home: SpotTheDifferenceScreen(
          key: challengeId != null ? ValueKey(challengeId) : null,
          initialDifficulty: difficulty,
          initialChallengeId: challengeId,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> startSession(WidgetTester tester) async {
    final start = find.byKey(const ValueKey('spot-start-button'));
    await tester.ensureVisible(start);
    await tester.pump();
    await tester.tap(start);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> tapNormalizedOnPanel(
    WidgetTester tester, {
    required double normX,
    required double normY,
    required double imageAspect,
    bool onPanelB = false,
  }) async {
    final panelKey = onPanelB
        ? const ValueKey('spot-image-panel-b')
        : const ValueKey('spot-image-panel-a');
    final panelFinder = find.byKey(panelKey);
    final panelRect = tester.getRect(panelFinder);

    final containerW = panelRect.width;
    final containerH = panelRect.height;
    final containerAspect = containerW / containerH;

    double renderedW;
    double renderedH;
    double offsetX;
    double offsetY;

    if (containerAspect > imageAspect) {
      renderedH = containerH;
      renderedW = containerH * imageAspect;
      offsetX = (containerW - renderedW) / 2;
      offsetY = 0;
    } else {
      renderedW = containerW;
      renderedH = containerW / imageAspect;
      offsetX = 0;
      offsetY = (containerH - renderedH) / 2;
    }

    final tapX = panelRect.left + offsetX + (normX * renderedW);
    final tapY = panelRect.top + offsetY + (normY * renderedH);

    await tester.tapAt(Offset(tapX, tapY));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> tapDifferenceOnPanel(
    WidgetTester tester,
    DifferenceTarget diff, {
    required double imageAspect,
    bool onPanelB = false,
  }) async {
    await tapNormalizedOnPanel(
      tester,
      normX: diff.x,
      normY: diff.y,
      imageAspect: imageAspect,
      onPanelB: onPanelB,
    );
  }

  Future<void> tapMissOnPanel(
    WidgetTester tester, {
    required double imageAspect,
  }) async {
    await tapNormalizedOnPanel(
      tester,
      normX: 0.05,
      normY: 0.05,
      imageAspect: imageAspect,
      onPanelB: false,
    );
  }

  group('Spot the Difference Screen Flow Tests', () {
    testWidgets(
      'intro renders mission brief and difficulty selector without manual level or map chooser',
      (tester) async {
        await pumpScreen(tester);

        expect(find.text('Spot the Difference'), findsWidgets);
        expect(find.text('Mission Brief'), findsOneWidget);
        expect(
          find.textContaining(
            'deals a random scene from your chosen difficulty',
          ),
          findsOneWidget,
        );
        expect(find.text('Selected Challenge'), findsNothing);
        expect(find.text('Previous'), findsNothing);
        expect(find.text('Next'), findsNothing);
        expect(find.textContaining('LEVEL '), findsNothing);
        expect(find.byKey(const ValueKey('spot-diff-easy')), findsOneWidget);
        expect(find.byKey(const ValueKey('spot-diff-medium')), findsOneWidget);
        expect(find.byKey(const ValueKey('spot-diff-hard')), findsOneWidget);
        expect(find.byKey(const ValueKey('spot-start-button')), findsOneWidget);
      },
    );

    testWidgets(
      'changing difficulty selects a random level from that difficulty tier on start',
      (tester) async {
        await pumpScreen(tester);

        final hardCard = find.byKey(const ValueKey('spot-diff-hard'));
        await tester.ensureVisible(hardCard);
        await tester.pump();
        await tester.tap(hardCard);
        await tester.pumpAndSettle();

        await startSession(tester);
        expect(find.textContaining('Hard • Found 0 of '), findsOneWidget);
        expect(find.text('40s'), findsOneWidget);

        final hardTitles = SpotTheDifferenceService.getChallengesByDifficulty(
          SpotDifferenceDifficulty.hard,
        ).map((c) => c.title).toList();
        expect(
          hardTitles.any((t) => find.text(t).evaluate().isNotEmpty),
          isTrue,
        );
      },
    );

    testWidgets(
      'all 9 integrated levels load cleanly with matching Image A and Image B sizes',
      (tester) async {
        for (final challenge in SpotTheDifferenceService.getAllChallenges()) {
          await pumpScreen(tester, challengeId: challenge.id);
          await startSession(tester);
          expect(tester.takeException(), isNull);
          expect(find.text(challenge.title), findsOneWidget);

          final rectA = tester.getRect(
            find.byKey(const ValueKey('spot-image-panel-a')),
          );
          final rectB = tester.getRect(
            find.byKey(const ValueKey('spot-image-panel-b')),
          );
          expect(rectA.width, closeTo(rectB.width, 0.5));
          expect(rectA.height, closeTo(rectB.height, 0.5));
        }
      },
    );

    testWidgets(
      'tapping discrepancy reveals markers on both panels and does not double-count',
      (tester) async {
        final challenge = SpotTheDifferenceService.getChallengeById('level_01');
        await pumpScreen(tester, challengeId: challenge.id);
        await startSession(tester);

        expect(find.textContaining('Found 0 of 13'), findsOneWidget);

        final diff1 = challenge.differences[0];
        await tapDifferenceOnPanel(
          tester,
          diff1,
          imageAspect: challenge.aspectRatio,
          onPanelB: false,
        );
        expect(find.textContaining('Found 1 of 13'), findsOneWidget);
        expect(find.text('1'), findsNWidgets(2));

        // Re-tapping on Image B should NOT increment
        await tapDifferenceOnPanel(
          tester,
          diff1,
          imageAspect: challenge.aspectRatio,
          onPanelB: true,
        );
        expect(find.textContaining('Found 1 of 13'), findsOneWidget);
      },
    );

    testWidgets(
      'tapping incorrect location registers mistake and Radar hint decrements cleanly',
      (tester) async {
        final challenge = SpotTheDifferenceService.getChallengeById('level_01');
        await pumpScreen(tester, challengeId: challenge.id);
        await startSession(tester);

        await tapMissOnPanel(tester, imageAspect: challenge.aspectRatio);
        expect(find.textContaining('Found 0 of 13'), findsOneWidget);
        expect(find.textContaining('(1 mistakes)'), findsOneWidget);

        expect(find.text('Radar (2)'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('spot-radar-hint-button')));
        await tester.pump();
        expect(find.text('Radar (1)'), findsOneWidget);
      },
    );

    testWidgets(
      'discovering all differences completes level, awards rewards, and supports replay and next challenge',
      (tester) async {
        final challenge = SpotTheDifferenceService.getChallengeById('level_03');
        await pumpScreen(tester, challengeId: challenge.id);
        final initialXp = ProgressService.instance.userProfile.totalXp;
        final initialExercises =
            ProgressService.instance.userProfile.totalExercisesCompleted;

        await startSession(tester);
        for (var i = 0; i < challenge.differences.length; i++) {
          await tapDifferenceOnPanel(
            tester,
            challenge.differences[i],
            imageAspect: challenge.aspectRatio,
            onPanelB: i % 2 == 1,
          );
        }
        await tester.pumpAndSettle();

        expect(find.text('Observation Complete'), findsOneWidget);
        expect(find.text('5 / 5 Differences'), findsOneWidget);
        expect(find.textContaining('100% touch accuracy'), findsOneWidget);
        expect(
          ProgressService.instance.userProfile.totalXp,
          greaterThan(initialXp),
        );
        expect(
          ProgressService.instance.userProfile.totalExercisesCompleted,
          equals(initialExercises + 1),
        );
        expect(
          ProgressService.instance.userProfile.observationPoints,
          greaterThan(0),
        );

        for (final diff in challenge.differences) {
          expect(find.textContaining(diff.description), findsOneWidget);
        }

        // Next Challenge deals another random challenge from Easy tier immediately
        final nextBtn = find.byKey(const ValueKey('spot-next-button'));
        await tester.ensureVisible(nextBtn);
        await tester.pump();
        await tester.tap(nextBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.textContaining('Easy • Found 0 of '), findsOneWidget);
        expect(find.text(challenge.title), findsNothing);
        final easyOthers = SpotTheDifferenceService.getChallengesByDifficulty(
          SpotDifferenceDifficulty.easy,
        ).where((c) => c.id != challenge.id).map((c) => c.title);
        expect(
          easyOthers.any((t) => find.text(t).evaluate().isNotEmpty),
          isTrue,
        );
      },
    );

    testWidgets('replay button restarts the same level cleanly', (
      tester,
    ) async {
      final challenge = SpotTheDifferenceService.getChallengeById('level_13');
      await pumpScreen(tester, challengeId: challenge.id);
      await startSession(tester);

      for (final diff in challenge.differences) {
        await tapDifferenceOnPanel(
          tester,
          diff,
          imageAspect: challenge.aspectRatio,
        );
      }
      await tester.pumpAndSettle();

      final replay = find.byKey(const ValueKey('spot-replay-button'));
      await tester.ensureVisible(replay);
      await tester.pump();
      await tester.tap(replay);
      await tester.pumpAndSettle();

      expect(find.textContaining('Hard • Found 0 of 4'), findsOneWidget);
      expect(find.byKey(const ValueKey('spot-image-panel-a')), findsOneWidget);
    });

    testWidgets('router navigation back to games screen works', (tester) async {
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => context.push('/spot-the-difference'),
                  child: const Text('Open spot the difference'),
                ),
              ),
            ),
          ),
          GoRoute(
            path: '/spot-the-difference',
            builder: (context, state) =>
                const SpotTheDifferenceScreen(initialChallengeId: 'level_13'),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        MaterialApp.router(routerConfig: router, theme: AppTheme.lightTheme),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open spot the difference'));
      await tester.pumpAndSettle();

      await startSession(tester);
      final challenge = SpotTheDifferenceService.getChallengeById('level_13');
      for (final diff in challenge.differences) {
        await tapDifferenceOnPanel(
          tester,
          diff,
          imageAspect: challenge.aspectRatio,
        );
      }
      await tester.pumpAndSettle();

      final backButton = find.byKey(const ValueKey('spot-games-button'));
      await tester.ensureVisible(backButton);
      await tester.pump();
      await tester.tap(backButton);
      await tester.pumpAndSettle();

      expect(find.text('Open spot the difference'), findsOneWidget);
    });

    for (final size in viewports) {
      for (final mode in [AppThemeMode.light, AppThemeMode.dark]) {
        testWidgets(
          'screen lays out with zero overflow at ${size.width.toInt()}x${size.height.toInt()} in ${mode.name} theme',
          (tester) async {
            await pumpScreen(tester, size: size, mode: mode);
            expect(tester.takeException(), isNull);

            await startSession(tester);
            expect(tester.takeException(), isNull);
            expect(
              find.byKey(const ValueKey('spot-image-panel-a')),
              findsOneWidget,
            );
            expect(
              find.byKey(const ValueKey('spot-image-panel-b')),
              findsOneWidget,
            );
          },
        );
      }
    }
  });
}
