import 'dart:io';
import 'dart:math';

import 'package:cognitive_gym/models/spot_the_difference.dart';
import 'package:cognitive_gym/services/spot_the_difference_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Reads pixel `(width, height)` directly from JPEG SOF markers on disk.
(int, int) _readJpegDimensions(String path) {
  final bytes = File(path).readAsBytesSync();
  expect(bytes.length, greaterThan(4));
  expect(bytes[0], equals(0xFF));
  expect(bytes[1], equals(0xD8));

  var i = 2;
  while (i + 3 < bytes.length) {
    if (bytes[i] != 0xFF) {
      i++;
      continue;
    }
    while (i < bytes.length && bytes[i] == 0xFF) {
      i++;
    }
    if (i >= bytes.length) break;
    final marker = bytes[i];
    i++;

    // SOF0..SOF3, SOF5..SOF7, SOF9..SOF11, SOF13..SOF15
    final isSof =
        (marker >= 0xC0 && marker <= 0xC3) ||
        (marker >= 0xC5 && marker <= 0xC7) ||
        (marker >= 0xC9 && marker <= 0xCB) ||
        (marker >= 0xCD && marker <= 0xCF);
    if (isSof && i + 7 <= bytes.length) {
      final height = (bytes[i + 3] << 8) | bytes[i + 4];
      final width = (bytes[i + 5] << 8) | bytes[i + 6];
      return (width, height);
    }

    if (i + 1 >= bytes.length) break;
    final segmentLength = (bytes[i] << 8) | bytes[i + 1];
    if (segmentLength < 2) break;
    i += segmentLength;
  }
  fail('No JPEG SOF marker found in $path');
}

void main() {
  group('SpotTheDifferenceService Catalog Tests', () {
    test('getAllChallenges returns the 9 integrated cartoon levels', () {
      final challenges = SpotTheDifferenceService.getAllChallenges();
      expect(challenges.length, equals(9));
      expect(
        challenges.map((c) => c.levelNumber).toList(),
        equals([1, 2, 3, 6, 7, 8, 11, 12, 13]),
      );
      expect(
        challenges.map((c) => c.id).toList(),
        equals([
          'level_01',
          'level_02',
          'level_03',
          'level_06',
          'level_07',
          'level_08',
          'level_11',
          'level_12',
          'level_13',
        ]),
      );
    });

    test('difficulty level slots identify available and missing levels', () {
      expect(
        SpotTheDifferenceService.missingLevelNumbersFor(
          SpotDifferenceDifficulty.easy,
        ),
        equals([4, 5]),
      );
      expect(
        SpotTheDifferenceService.missingLevelNumbersFor(
          SpotDifferenceDifficulty.medium,
        ),
        equals([9, 10]),
      );
      expect(
        SpotTheDifferenceService.missingLevelNumbersFor(
          SpotDifferenceDifficulty.hard,
        ),
        equals([14, 15]),
      );
      expect(
        SpotTheDifferenceService.missingLevelNumbers,
        equals([4, 5, 9, 10, 14, 15]),
      );
    });

    test(
      'every challenge has unique ID, individual aligned image assets on disk, and matching dimensions',
      () {
        final challenges = SpotTheDifferenceService.getAllChallenges();
        final ids = <String>{};

        for (final challenge in challenges) {
          expect(challenge.id, isNotEmpty);
          expect(ids.add(challenge.id), isTrue, reason: 'Duplicate ID');
          expect(challenge.title, isNotEmpty);
          expect(challenge.themeTag, isNotEmpty);
          expect(challenge.description, isNotEmpty);
          expect(
            challenge.imageAssetA,
            startsWith('assets/images/spot_difference/'),
          );
          expect(
            challenge.imageAssetB,
            startsWith('assets/images/spot_difference/'),
          );
          expect(challenge.imageAssetA, endsWith('/image_A.jpg'));
          expect(challenge.imageAssetB, endsWith('/image_B.jpg'));
          expect(challenge.imageAssetA, isNot(contains('original_pair')));
          expect(challenge.imageAssetB, isNot(contains('original_pair')));

          expect(
            File(challenge.imageAssetA).existsSync(),
            isTrue,
            reason: 'Missing asset ${challenge.imageAssetA}',
          );
          expect(
            File(challenge.imageAssetB).existsSync(),
            isTrue,
            reason: 'Missing asset ${challenge.imageAssetB}',
          );

          final (wA, hA) = _readJpegDimensions(challenge.imageAssetA);
          final (wB, hB) = _readJpegDimensions(challenge.imageAssetB);
          expect(
            wA,
            equals(wB),
            reason: 'Width mismatch in ${challenge.id}: $wA vs $wB',
          );
          expect(
            hA,
            equals(hB),
            reason: 'Height mismatch in ${challenge.id}: $hA vs $hB',
          );
          expect(wA, equals(challenge.imageWidth));
          expect(hA, equals(challenge.imageHeight));
        }
      },
    );

    test(
      'every challenge has verified differences with valid coordinates and unambiguous centers',
      () {
        final challenges = SpotTheDifferenceService.getAllChallenges();

        for (final challenge in challenges) {
          expect(challenge.differences.length, greaterThanOrEqualTo(4));
          expect(
            challenge.totalDifferences,
            equals(challenge.differences.length),
          );

          final diffIds = <String>{};
          for (final diff in challenge.differences) {
            expect(diff.id, isNotEmpty);
            expect(
              diffIds.add(diff.id),
              isTrue,
              reason: 'Duplicate difference ID in ${challenge.id}',
            );
            expect(diff.description, isNotEmpty);
            expect(diff.x, inExclusiveRange(0.0, 1.0));
            expect(diff.y, inExclusiveRange(0.0, 1.0));
            expect(diff.radius, inExclusiveRange(0.02, 0.20));

            // Center hit must uniquely resolve to this target when none discovered
            final matched = challenge.findMatchingDifference(
              normX: diff.x,
              normY: diff.y,
              discoveredIds: const {},
            );
            expect(
              matched?.id,
              equals(diff.id),
              reason:
                  'Center tap on ${challenge.id}.${diff.id} must resolve unambiguously to itself',
            );

            // Distant tap must not match this target
            expect(
              diff.containsNormalized(
                0.05,
                0.05,
                aspectRatio: challenge.aspectRatio,
              ),
              isFalse,
              reason: 'Corner (0.05, 0.05) should remain outside ${diff.id}',
            );
          }
        }
      },
    );

    test(
      'findMatchingDifference detects target and respects discovered set',
      () {
        final challenge = SpotTheDifferenceService.getChallengeById('level_01');
        final firstDiff = challenge.differences.first;

        final discovered = <String>{};
        final hit1 = challenge.findMatchingDifference(
          normX: firstDiff.x,
          normY: firstDiff.y,
          discoveredIds: discovered,
        );

        expect(hit1, isNotNull);
        expect(hit1!.id, equals(firstDiff.id));

        // Mark as discovered and tap same location again
        discovered.add(firstDiff.id);
        final hit2 = challenge.findMatchingDifference(
          normX: firstDiff.x,
          normY: firstDiff.y,
          discoveredIds: discovered,
        );

        expect(
          hit2,
          isNull,
          reason: 'Already discovered difference cannot be re-detected',
        );
      },
    );

    test('getChallengeById returns matching challenge or fallback', () {
      final c1 = SpotTheDifferenceService.getChallengeById('level_01');
      expect(c1.id, equals('level_01'));
      expect(c1.title, equals('Morning Study Corner'));

      final c6 = SpotTheDifferenceService.getChallengeById('level_06');
      expect(c6.id, equals('level_06'));
      expect(c6.difficulty, equals(SpotDifferenceDifficulty.medium));

      final c11 = SpotTheDifferenceService.getChallengeById('level_11');
      expect(c11.id, equals('level_11'));
      expect(c11.difficulty, equals(SpotDifferenceDifficulty.hard));

      final fallback = SpotTheDifferenceService.getChallengeById(
        'non_existent',
      );
      expect(fallback.id, equals('level_01'));
    });

    test('getChallengesByDifficulty filters cleanly into 3/3/3 tiers', () {
      final easy = SpotTheDifferenceService.getChallengesByDifficulty(
        SpotDifferenceDifficulty.easy,
      );
      final medium = SpotTheDifferenceService.getChallengesByDifficulty(
        SpotDifferenceDifficulty.medium,
      );
      final hard = SpotTheDifferenceService.getChallengesByDifficulty(
        SpotDifferenceDifficulty.hard,
      );

      expect(easy.length, equals(3));
      expect(medium.length, equals(3));
      expect(hard.length, equals(3));
      expect(
        easy.every((c) => c.levelNumber >= 1 && c.levelNumber <= 5),
        isTrue,
      );
      expect(
        medium.every((c) => c.levelNumber >= 6 && c.levelNumber <= 10),
        isTrue,
      );
      expect(
        hard.every((c) => c.levelNumber >= 11 && c.levelNumber <= 15),
        isTrue,
      );
    });

    test('getRandomChallenge excludes recent IDs when possible', () {
      final c1 = SpotTheDifferenceService.getRandomChallenge(
        random: Random(42),
      );
      expect(c1.id, isNotEmpty);

      final c2 = SpotTheDifferenceService.getRandomChallenge(
        excludeIds: {c1.id},
        random: Random(42),
      );
      expect(c2.id, isNot(equals(c1.id)));
    });
  });
}
