import 'package:cognitive_gym/models/sequence_engine_models.dart';
import 'package:cognitive_gym/services/sequence_game_engine.dart';
import 'package:cognitive_gym/services/sequence_stats_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// Helper advancing fake widget clock across playback until [awaitingInput].
  Future<Duration> advanceToInput(
    WidgetTester tester,
    SequenceGameEngine engine, {
    Duration elapsed = Duration.zero,
  }) async {
    var total = elapsed;
    var guard = 0;
    while (engine.phase != SequenceEnginePhase.awaitingInput && guard < 200) {
      const step = Duration(milliseconds: 50);
      await tester.pump(step);
      total += step;
      guard++;
    }
    expect(engine.phase, SequenceEnginePhase.awaitingInput);
    return total;
  }

  group('SequenceGameEngine — Generation & Mode Configs', () {
    test('seeded engines generate identical deterministic sequences', () {
      final a = SequenceGameEngine(seed: 12345);
      final b = SequenceGameEngine(seed: 12345);
      addTearDown(a.dispose);
      addTearDown(b.dispose);

      for (final mode in SequenceGameMode.values) {
        final seqA = a.generateSequence(length: 8, tileCount: mode.tileCount);
        final seqB = b.generateSequence(length: 8, tileCount: mode.tileCount);
        expect(seqA, equals(seqB));
        expect(seqA.length, equals(8));
        expect(seqA.every((id) => id >= 0 && id < mode.tileCount), isTrue);
      }
    });

    test('sequence generation avoids triple consecutive identical tokens', () {
      final engine = SequenceGameEngine(seed: 99);
      addTearDown(engine.dispose);

      for (var trial = 0; trial < 30; trial++) {
        final seq = engine.generateSequence(length: 12, tileCount: 4);
        for (var i = 2; i < seq.length; i++) {
          final isTriple = seq[i] == seq[i - 1] && seq[i - 1] == seq[i - 2];
          expect(isTriple, isFalse);
        }
      }
    });

    test('rejects invalid generation parameters', () {
      final engine = SequenceGameEngine(seed: 1);
      addTearDown(engine.dispose);

      expect(
        () => engine.generateSequence(length: 0, tileCount: 6),
        throwsArgumentError,
      );
      expect(
        () => engine.generateSequence(length: 4, tileCount: 0),
        throwsArgumentError,
      );
    });

    test('all five modes provide distinct tile sets and ordering rules', () {
      expect(SequenceGameMode.values.length, equals(5));
      expect(SequenceGameMode.colorSequence.tileCount, equals(6));
      expect(SequenceGameMode.numberRecall.tileCount, equals(9));
      expect(SequenceGameMode.shapeSequence.tileCount, equals(6));
      expect(SequenceGameMode.reverseRecall.isReverseOrder, isTrue);
      expect(SequenceGameMode.speedChallenge.hasSpeedPressure, isTrue);

      for (final mode in SequenceGameMode.values) {
        final tiles = SequenceTileCatalog.tilesForMode(mode);
        expect(tiles.length, equals(mode.tileCount));
      }
    });

    test(
      'all four difficulties scale sequence length, display window, and timers',
      () {
        const tiers = SequenceGameDifficulty.values;
        expect(tiers.length, equals(4));

        for (var i = 0; i < tiers.length - 1; i++) {
          expect(tiers[i + 1].startLength, greaterThan(tiers[i].startLength));
          expect(tiers[i + 1].maxLength, greaterThan(tiers[i].maxLength));
          expect(
            tiers[i + 1].displayDurationMs,
            lessThan(tiers[i].displayDurationMs),
          );
          expect(
            tiers[i + 1].inputSecondsPerRound,
            lessThan(tiers[i].inputSecondsPerRound),
          );
        }

        for (final diff in tiers) {
          expect(
            diff.effectiveDisplayMs(mode: SequenceGameMode.speedChallenge),
            lessThan(
              diff.effectiveDisplayMs(mode: SequenceGameMode.colorSequence),
            ),
          );
          expect(
            diff.effectiveInputSeconds(mode: SequenceGameMode.speedChallenge),
            lessThan(
              diff.effectiveInputSeconds(mode: SequenceGameMode.colorSequence),
            ),
          );
        }
      },
    );
  });

  group('SequenceGameEngine — State Machine, Validation & Progression', () {
    testWidgets(
      'ignores taps during preparing, showing, and out-of-range tiles',
      (tester) async {
        final base = DateTime(2026, 1, 1, 12, 0, 0);
        var elapsed = Duration.zero;
        final engine = SequenceGameEngine(
          seed: 7,
          clock: () => base.add(elapsed),
        );
        addTearDown(engine.dispose);

        expect(engine.submitTileInput(0), isFalse); // idle

        engine.startSession(
          mode: SequenceGameMode.colorSequence,
          difficulty: SequenceGameDifficulty.easy,
        );
        expect(engine.phase, SequenceEnginePhase.preparing);
        expect(engine.submitTileInput(0), isFalse);

        await tester.pump(const Duration(milliseconds: 500));
        elapsed += const Duration(milliseconds: 500);
        expect(engine.phase, SequenceEnginePhase.showing);
        expect(engine.submitTileInput(0), isFalse);

        elapsed = await advanceToInput(tester, engine, elapsed: elapsed);
        expect(engine.submitTileInput(-1), isFalse);
        expect(engine.submitTileInput(99), isFalse);
        engine.dispose();
      },
    );

    testWidgets(
      'validates forward sequences accurately and scales sequence length',
      (tester) async {
        final base = DateTime(2026, 1, 1, 12, 0, 0);
        var elapsed = Duration.zero;
        final engine = SequenceGameEngine(
          seed: 10,
          clock: () => base.add(elapsed),
        );
        addTearDown(engine.dispose);

        engine.startSession(
          mode: SequenceGameMode.colorSequence,
          difficulty: SequenceGameDifficulty.easy,
        );
        expect(engine.currentSequenceLength, equals(3));

        elapsed = await advanceToInput(tester, engine, elapsed: elapsed);
        final expected1 = List<int>.of(engine.expectedSequence);
        expect(expected1, equals(engine.shownSequence));

        await tester.pump(const Duration(milliseconds: 400));
        elapsed += const Duration(milliseconds: 400);
        for (final tileId in expected1) {
          expect(engine.submitTileInput(tileId), isTrue);
        }

        expect(engine.phase, SequenceEnginePhase.roundSuccess);
        expect(engine.correctRounds, equals(1));
        expect(engine.highestSequenceCompleted, equals(3));
        expect(engine.streak, equals(1));
        expect(engine.totalScore, greaterThan(0));
        expect(engine.currentSequenceLength, equals(4));

        await tester.pump(engine.feedbackDuration);
        elapsed += engine.feedbackDuration;
        expect(engine.roundNumber, equals(2));
        expect(engine.currentSequenceLength, equals(4));
        engine.dispose();
      },
    );

    testWidgets('reverse recall mode enforces strictly backwards order', (
      tester,
    ) async {
      final base = DateTime(2026, 1, 1, 12, 0, 0);
      var elapsed = Duration.zero;
      final engine = SequenceGameEngine(
        seed: 21,
        clock: () => base.add(elapsed),
      );
      addTearDown(engine.dispose);

      engine.startSession(
        mode: SequenceGameMode.reverseRecall,
        difficulty: SequenceGameDifficulty.easy,
      );
      elapsed = await advanceToInput(tester, engine, elapsed: elapsed);

      expect(
        engine.expectedSequence,
        equals(engine.shownSequence.reversed.toList()),
      );

      if (engine.shownSequence.first != engine.expectedSequence.first) {
        expect(engine.submitTileInput(engine.shownSequence.first), isTrue);
        expect(engine.phase, SequenceEnginePhase.roundFailed);
        expect(engine.incorrectRounds, equals(1));
      }

      await tester.pump(engine.feedbackDuration);
      elapsed += engine.feedbackDuration;
      elapsed = await advanceToInput(tester, engine, elapsed: elapsed);
      for (final tileId in engine.expectedSequence) {
        engine.submitTileInput(tileId);
      }
      expect(engine.phase, SequenceEnginePhase.roundSuccess);
      expect(engine.correctRounds, equals(1));
      engine.dispose();
    });

    testWidgets('timer expiration triggers round timeout failure cleanly', (
      tester,
    ) async {
      final base = DateTime(2026, 1, 1, 12, 0, 0);
      var elapsed = Duration.zero;
      final engine = SequenceGameEngine(
        seed: 33,
        clock: () => base.add(elapsed),
      );
      addTearDown(engine.dispose);

      engine.startSession(
        mode: SequenceGameMode.speedChallenge,
        difficulty: SequenceGameDifficulty.expert, // 6s strict input limit
      );
      elapsed = await advanceToInput(tester, engine, elapsed: elapsed);
      expect(engine.remainingInputSeconds, equals(6));

      await tester.pump(const Duration(seconds: 6));
      elapsed += const Duration(seconds: 6);
      expect(engine.phase, SequenceEnginePhase.roundFailed);
      expect(engine.incorrectRounds, equals(1));
      expect(engine.roundRecords.last.timedOut, isTrue);
      engine.dispose();
    });

    testWidgets(
      'pause and resume suspend timers without losing round progress',
      (tester) async {
        final base = DateTime(2026, 1, 1, 12, 0, 0);
        var elapsed = Duration.zero;
        final engine = SequenceGameEngine(
          seed: 44,
          clock: () => base.add(elapsed),
        );
        addTearDown(engine.dispose);

        engine.startSession(
          mode: SequenceGameMode.numberRecall,
          difficulty: SequenceGameDifficulty.medium,
        );
        elapsed = await advanceToInput(tester, engine, elapsed: elapsed);

        final expected = List<int>.of(engine.expectedSequence);
        engine.submitTileInput(expected.first);
        await tester.pump(const Duration(seconds: 3));
        elapsed += const Duration(seconds: 3);
        final secAtPause = engine.remainingInputSeconds;

        engine.pause();
        expect(engine.phase, SequenceEnginePhase.paused);
        expect(engine.submitTileInput(expected[1]), isFalse);

        await tester.pump(const Duration(seconds: 20));
        elapsed += const Duration(seconds: 20);
        expect(engine.phase, SequenceEnginePhase.paused);
        expect(engine.remainingInputSeconds, equals(secAtPause));

        engine.resume();
        expect(engine.phase, SequenceEnginePhase.awaitingInput);
        for (var i = 1; i < expected.length; i++) {
          expect(engine.submitTileInput(expected[i]), isTrue);
        }
        expect(engine.phase, SequenceEnginePhase.roundSuccess);
        engine.dispose();
      },
    );

    testWidgets(
      'completes full multi-round session and builds accurate summary',
      (tester) async {
        final base = DateTime(2026, 1, 1, 12, 0, 0);
        var elapsed = Duration.zero;
        final engine = SequenceGameEngine(
          seed: 55,
          clock: () => base.add(elapsed),
        );
        addTearDown(engine.dispose);

        engine.startSession(
          mode: SequenceGameMode.shapeSequence,
          difficulty: SequenceGameDifficulty
              .easy, // 5 rounds: 3 -> 4 -> 5(fail) -> 4 -> 5
        );

        for (var round = 0; round < 5; round++) {
          elapsed = await advanceToInput(tester, engine, elapsed: elapsed);
          await tester.pump(const Duration(milliseconds: 250));
          elapsed += const Duration(milliseconds: 250);
          if (round == 2) {
            final wrong = (engine.expectedSequence.first + 1) % 6;
            engine.submitTileInput(wrong);
          } else {
            for (final id in engine.expectedSequence) {
              engine.submitTileInput(id);
            }
          }
          await tester.pump(engine.feedbackDuration);
          elapsed += engine.feedbackDuration;
        }

        expect(engine.phase, SequenceEnginePhase.completed);
        final summary = engine.buildSessionResult();
        expect(summary.totalRounds, equals(5));
        expect(summary.correctAnswers, equals(4));
        expect(summary.incorrectAnswers, equals(1));
        expect(summary.accuracyPercentage, closeTo(80.0, 0.01));
        expect(summary.highestSequenceCompleted, equals(5));
        expect(summary.totalScore, greaterThan(0));
        expect(summary.averageResponseTimeMs, greaterThan(0));
        expect(summary.bestStreak, equals(2));
      },
    );
  });

  group('SequenceStatsService Persistence', () {
    test(
      'records sessions per user, persists aggregates, and flags personal bests',
      () async {
        SharedPreferences.setMockInitialValues({});
        await SequenceStatsService.instance.init(userId: 'test_user');
        await SequenceStatsService.instance.clearStats();

        final r1 = SequenceSessionResult(
          sessionId: 's1',
          mode: SequenceGameMode.colorSequence,
          difficulty: SequenceGameDifficulty.easy,
          totalRounds: 5,
          correctAnswers: 4,
          incorrectAnswers: 1,
          highestSequenceCompleted: 5,
          totalInputsCorrect: 14,
          totalInputsWrong: 1,
          accuracyPercentage: 80.0,
          averageResponseTimeMs: 1200,
          totalScore: 420,
          performanceScore: 64.0,
          sessionDurationSeconds: 25,
          bestStreak: 3,
          rounds: const [],
          completedAt: DateTime(2026, 1, 1, 12, 0),
        );

        final isPb1 = await SequenceStatsService.instance.recordSession(r1);
        expect(isPb1, isTrue);

        // Re-init simulates restart
        await SequenceStatsService.instance.init(userId: 'test_user');
        final loaded = SequenceStatsService.instance.stats;
        expect(loaded.sessionsPlayed, equals(1));
        expect(loaded.bestScore, equals(420));
        expect(loaded.highestSequenceCompleted, equals(5));
        expect(loaded.overallAccuracyPercent, closeTo(80.0, 0.01));
        expect(loaded.averageResponseTimeMs, equals(1200));
        expect(
          loaded.statsForMode(SequenceGameMode.colorSequence).sessionsPlayed,
          equals(1),
        );
      },
    );
  });
}
