import 'dart:math';

import '../models/spot_the_difference.dart';

/// Repository of verified Spot the Difference image-pair challenges and target metadata.
///
/// Difficulty level allocation:
/// - Easy Mode (Levels 1-5): Levels 1, 2, 3 available (Levels 4, 5 missing from pack)
/// - Medium Mode (Levels 6-10): Levels 6, 7, 8 available (Levels 9, 10 missing from pack)
/// - Hard Mode (Levels 11-15): Levels 11, 12, 13 available (Levels 14, 15 missing from pack)
class SpotTheDifferenceService {
  SpotTheDifferenceService._();

  /// Expected level slots (min, max) inclusive per difficulty mode.
  static const Map<SpotDifferenceDifficulty, (int, int)> difficultyLevelSlots =
      {
        SpotDifferenceDifficulty.easy: (1, 5),
        SpotDifferenceDifficulty.medium: (6, 10),
        SpotDifferenceDifficulty.hard: (11, 15),
      };

  static const List<SpotDifferenceChallenge> _challenges = [
    // =========================================================================
    // EASY MODE — Levels 1-5 (Levels 1-3 integrated; Levels 4-5 missing)
    // =========================================================================
    SpotDifferenceChallenge(
      id: 'level_01',
      levelNumber: 1,
      title: 'Morning Study Corner',
      themeTag: 'Study Room',
      difficulty: SpotDifferenceDifficulty.easy,
      description:
          'Spot 13 colorful object swaps around this sunlit wooden study desk.',
      imageAssetA:
          'assets/images/spot_difference/easy/level_01_study_room/image_A.jpg',
      imageAssetB:
          'assets/images/spot_difference/easy/level_01_study_room/image_B.jpg',
      imageWidth: 762,
      imageHeight: 778,
      differences: [
        DifferenceTarget(
          id: 'shelf_book',
          description: 'Upper shelf blue book swapped for red',
          x: 0.146,
          y: 0.151,
          radius: 0.055,
        ),
        DifferenceTarget(
          id: 'bookshelf_owl',
          description: 'Owl figurine removed from upper shelf',
          x: 0.298,
          y: 0.261,
          radius: 0.065,
        ),
        DifferenceTarget(
          id: 'wall_calendar',
          description: 'Wall calendar month changed from FEB to MAR',
          x: 0.505,
          y: 0.081,
          radius: 0.060,
        ),
        DifferenceTarget(
          id: 'wall_painting',
          description: 'Sun painting changed to crescent moon scene',
          x: 0.687,
          y: 0.088,
          radius: 0.078,
        ),
        DifferenceTarget(
          id: 'window_blossoms',
          description: 'Window greenery changed to pink cherry blossoms',
          x: 0.935,
          y: 0.211,
          radius: 0.070,
        ),
        DifferenceTarget(
          id: 'coffee_mug',
          description: 'Red heart added onto desk coffee mug',
          x: 0.142,
          y: 0.471,
          radius: 0.050,
        ),
        DifferenceTarget(
          id: 'book_bookmark',
          description: 'Red ribbon bookmark added in open notebook',
          x: 0.630,
          y: 0.466,
          radius: 0.055,
        ),
        DifferenceTarget(
          id: 'alarm_clock',
          description: 'Desk alarm clock changed from cream to red',
          x: 0.773,
          y: 0.372,
          radius: 0.055,
        ),
        DifferenceTarget(
          id: 'water_bottle',
          description: 'Water bottle changed from blue to purple',
          x: 0.869,
          y: 0.422,
          radius: 0.048,
        ),
        DifferenceTarget(
          id: 'desk_headphones',
          description: 'Black headphones removed from right side of desk',
          x: 0.846,
          y: 0.518,
          radius: 0.055,
        ),
        DifferenceTarget(
          id: 'chair_cushion',
          description: 'Desk chair seat changed from yellow to blue',
          x: 0.506,
          y: 0.711,
          radius: 0.075,
        ),
        DifferenceTarget(
          id: 'floor_pot',
          description: 'Plant pot changed from cream to orange',
          x: 0.110,
          y: 0.866,
          radius: 0.065,
        ),
        DifferenceTarget(
          id: 'rug_stripes',
          description: 'Rug stripe palette changed from blue to orange',
          x: 0.315,
          y: 0.955,
          radius: 0.075,
        ),
      ],
    ),
    SpotDifferenceChallenge(
      id: 'level_02',
      levelNumber: 2,
      title: 'Afternoon Desk Study',
      themeTag: 'Study Room',
      difficulty: SpotDifferenceDifficulty.easy,
      description:
          'Find 8 subtle swaps between a busy study desk in August and September.',
      imageAssetA:
          'assets/images/spot_difference/easy/level_02_study_desk_alt/image_A.jpg',
      imageAssetB:
          'assets/images/spot_difference/easy/level_02_study_desk_alt/image_B.jpg',
      imageWidth: 761,
      imageHeight: 769,
      differences: [
        DifferenceTarget(
          id: 'globe_to_plant',
          description: 'Shelf globe replaced with a potted vine plant',
          x: 0.280,
          y: 0.197,
          radius: 0.075,
        ),
        DifferenceTarget(
          id: 'calendar_month',
          description: 'Calendar header changed from Aug to Sep',
          x: 0.428,
          y: 0.157,
          radius: 0.060,
        ),
        DifferenceTarget(
          id: 'window_bird',
          description: 'Black bird added outside the right windowpane',
          x: 0.789,
          y: 0.134,
          radius: 0.065,
        ),
        DifferenceTarget(
          id: 'painting_sun',
          description: 'Yellow sun removed from mountain wall frame',
          x: 0.928,
          y: 0.296,
          radius: 0.065,
        ),
        DifferenceTarget(
          id: 'clock_to_mug',
          description: 'Alarm clock replaced with a steaming blue mug',
          x: 0.659,
          y: 0.423,
          radius: 0.055,
        ),
        DifferenceTarget(
          id: 'bottle_cap',
          description: 'Water bottle cap changed from orange to dark blue',
          x: 0.787,
          y: 0.417,
          radius: 0.048,
        ),
        DifferenceTarget(
          id: 'rug_stripes',
          description: 'Rug border stripes changed from blue to red',
          x: 0.403,
          y: 0.923,
          radius: 0.080,
        ),
        DifferenceTarget(
          id: 'sneakers_color',
          description: 'Pair of floor sneakers changed from blue to red',
          x: 0.858,
          y: 0.908,
          radius: 0.070,
        ),
      ],
    ),
    SpotDifferenceChallenge(
      id: 'level_03',
      levelNumber: 3,
      title: 'Sunlit Living Room',
      themeTag: 'Living Room',
      difficulty: SpotDifferenceDifficulty.easy,
      description:
          'Spot 5 relaxing home details hidden around this bright sofa lounge.',
      imageAssetA:
          'assets/images/spot_difference/easy/level_03_living_room/image_A.jpg',
      imageAssetB:
          'assets/images/spot_difference/easy/level_03_living_room/image_B.jpg',
      imageWidth: 860,
      imageHeight: 732,
      differences: [
        DifferenceTarget(
          id: 'shelf_books',
          description: 'Middle book missing from top bookshelf row',
          x: 0.270,
          y: 0.233,
          radius: 0.060,
        ),
        DifferenceTarget(
          id: 'wall_art',
          description: 'Framed daytime sun switched to night moon and stars',
          x: 0.873,
          y: 0.283,
          radius: 0.065,
        ),
        DifferenceTarget(
          id: 'sofa_pillow',
          description: 'Left plaid throw pillow changed from green to blue',
          x: 0.500,
          y: 0.504,
          radius: 0.065,
        ),
        DifferenceTarget(
          id: 'table_mug',
          description: 'Steaming white tea mug added on coffee table',
          x: 0.541,
          y: 0.748,
          radius: 0.055,
        ),
        DifferenceTarget(
          id: 'cat_tail',
          description: 'Sleeping cat tail tucked out over cushion rim',
          x: 0.880,
          y: 0.900,
          radius: 0.055,
        ),
      ],
    ),

    // =========================================================================
    // MEDIUM MODE — Levels 6-10 (Levels 6-8 integrated; Levels 9-10 missing)
    // =========================================================================
    SpotDifferenceChallenge(
      id: 'level_06',
      levelNumber: 6,
      title: 'Starlight Kids Bedroom',
      themeTag: 'Bedroom',
      difficulty: SpotDifferenceDifficulty.medium,
      description:
          'Inspect 5 playful bedroom shifts—including textiles, toys, and wall decor.',
      imageAssetA:
          'assets/images/spot_difference/medium/level_06_bedroom/image_A.jpg',
      imageAssetB:
          'assets/images/spot_difference/medium/level_06_bedroom/image_B.jpg',
      imageWidth: 860,
      imageHeight: 887,
      differences: [
        DifferenceTarget(
          id: 'hanging_star',
          description: 'Smiling wall star changed from yellow to blue',
          x: 0.376,
          y: 0.169,
          radius: 0.055,
        ),
        DifferenceTarget(
          id: 'window_blooms',
          description: 'Pink flowers bloom on the windowsill plant',
          x: 0.943,
          y: 0.339,
          radius: 0.060,
        ),
        DifferenceTarget(
          id: 'bear_bowtie',
          description: 'Teddy bear bow tie changed from red to blue',
          x: 0.695,
          y: 0.441,
          radius: 0.050,
        ),
        DifferenceTarget(
          id: 'bedspread',
          description: 'Star-patterned duvet changed from blue to red',
          x: 0.673,
          y: 0.620,
          radius: 0.095,
        ),
        DifferenceTarget(
          id: 'toy_car',
          description: 'Toy car on playroom rug changed from red to yellow',
          x: 0.693,
          y: 0.873,
          radius: 0.060,
        ),
      ],
    ),
    SpotDifferenceChallenge(
      id: 'level_07',
      levelNumber: 7,
      title: 'Sunny Bistro Counter',
      themeTag: 'Cafe',
      difficulty: SpotDifferenceDifficulty.medium,
      description:
          'Locate 7 tricky pastry-counter and tabletop swaps across this bustling bistro.',
      imageAssetA:
          'assets/images/spot_difference/medium/level_07_sunny_cafe/image_A.jpg',
      imageAssetB:
          'assets/images/spot_difference/medium/level_07_sunny_cafe/image_B.jpg',
      imageWidth: 860,
      imageHeight: 761,
      differences: [
        DifferenceTarget(
          id: 'jar_lid',
          description: 'Middle cookie jar lid changed from beige to red',
          x: 0.351,
          y: 0.183,
          radius: 0.050,
        ),
        DifferenceTarget(
          id: 'chalk_heart',
          description: 'White heart emblem added onto chalkboard cup',
          x: 0.556,
          y: 0.236,
          radius: 0.050,
        ),
        DifferenceTarget(
          id: 'lamp_color',
          description: 'Pendant light shade changed from yellow to coral',
          x: 0.691,
          y: 0.183,
          radius: 0.060,
        ),
        DifferenceTarget(
          id: 'display_pastries',
          description:
              'Left display pastry slice changed from vanilla to chocolate',
          x: 0.237,
          y: 0.571,
          radius: 0.065,
        ),
        DifferenceTarget(
          id: 'table_flowers',
          description: 'Table vase flowers changed from pink to yellow',
          x: 0.620,
          y: 0.608,
          radius: 0.040,
        ),
        DifferenceTarget(
          id: 'sugar_to_mug',
          description: 'Sugar bowl replaced with a steaming coffee mug',
          x: 0.680,
          y: 0.668,
          radius: 0.042,
        ),
        DifferenceTarget(
          id: 'chair_cushion',
          description: 'Coral backrest cushion added on right chair',
          x: 0.829,
          y: 0.759,
          radius: 0.065,
        ),
      ],
    ),
    SpotDifferenceChallenge(
      id: 'level_08',
      levelNumber: 8,
      title: 'Pastel Pastry Cafe',
      themeTag: 'Cafe',
      difficulty: SpotDifferenceDifficulty.medium,
      description:
          'Scan the pastry counter, chalkboard art, and coffee table for 7 crisp edits.',
      imageAssetA:
          'assets/images/spot_difference/medium/level_08_pastry_cafe/image_A.jpg',
      imageAssetB:
          'assets/images/spot_difference/medium/level_08_pastry_cafe/image_B.jpg',
      imageWidth: 860,
      imageHeight: 733,
      differences: [
        DifferenceTarget(
          id: 'shelf_plant',
          description:
              'Shelf pot changed from cream to brown with trailing vines',
          x: 0.317,
          y: 0.239,
          radius: 0.075,
        ),
        DifferenceTarget(
          id: 'chalk_heart',
          description: 'Chalkboard coffee steam replaced with a drawn heart',
          x: 0.527,
          y: 0.220,
          radius: 0.048,
        ),
        DifferenceTarget(
          id: 'lamp_yellow',
          description: 'Right pendant lamp changed from dark slate to yellow',
          x: 0.691,
          y: 0.101,
          radius: 0.060,
        ),
        DifferenceTarget(
          id: 'cake_berry',
          description: 'Pastry cake topping changed from cherry to strawberry',
          x: 0.522,
          y: 0.465,
          radius: 0.045,
        ),
        DifferenceTarget(
          id: 'table_flowers',
          description: 'Hydrangea bouquet changed from pink to purple',
          x: 0.450,
          y: 0.682,
          radius: 0.055,
        ),
        DifferenceTarget(
          id: 'plate_cookie',
          description: 'Croissant swapped for a chocolate-chip cookie',
          x: 0.556,
          y: 0.857,
          radius: 0.050,
        ),
        DifferenceTarget(
          id: 'table_mug',
          description: 'Foreground table mug changed from white to green',
          x: 0.705,
          y: 0.815,
          radius: 0.050,
        ),
      ],
    ),

    // =========================================================================
    // HARD MODE — Levels 11-15 (Levels 11-13 integrated; Levels 14-15 missing)
    // =========================================================================
    SpotDifferenceChallenge(
      id: 'level_11',
      levelNumber: 11,
      title: 'Morning Espresso Bar',
      themeTag: 'Cafe',
      difficulty: SpotDifferenceDifficulty.hard,
      description:
          'Catch 7 hard-mode changes tucked across shelves, espresso bar, and seating.',
      imageAssetA:
          'assets/images/spot_difference/hard/level_11_morning_cafe/image_A.jpg',
      imageAssetB:
          'assets/images/spot_difference/hard/level_11_morning_cafe/image_B.jpg',
      imageWidth: 860,
      imageHeight: 772,
      differences: [
        DifferenceTarget(
          id: 'vine_blossoms',
          description: 'Pink blossoms added along upper-left hanging vine',
          x: 0.105,
          y: 0.165,
          radius: 0.060,
        ),
        DifferenceTarget(
          id: 'chalk_heart',
          description: 'Heart emblem added inside chalkboard coffee cup',
          x: 0.554,
          y: 0.152,
          radius: 0.050,
        ),
        DifferenceTarget(
          id: 'lamp_red',
          description: 'Right hanging lamp shade changed from dark grey to red',
          x: 0.719,
          y: 0.158,
          radius: 0.060,
        ),
        DifferenceTarget(
          id: 'cake_dome',
          description:
              'Strawberry shortcake replaced with chocolate cake inside dome',
          x: 0.705,
          y: 0.396,
          radius: 0.065,
        ),
        DifferenceTarget(
          id: 'espresso_cups',
          description: 'Two espresso cups removed from machine drip tray',
          x: 0.305,
          y: 0.535,
          radius: 0.055,
        ),
        DifferenceTarget(
          id: 'chair_cushion',
          description: 'Left chair back pillow changed from yellow to sky blue',
          x: 0.220,
          y: 0.787,
          radius: 0.065,
        ),
        DifferenceTarget(
          id: 'plate_cookies',
          description: 'Second cookie added on foreground saucer plate',
          x: 0.613,
          y: 0.800,
          radius: 0.055,
        ),
      ],
    ),
    SpotDifferenceChallenge(
      id: 'level_12',
      levelNumber: 12,
      title: 'Arched Window Cafe',
      themeTag: 'Cafe',
      difficulty: SpotDifferenceDifficulty.hard,
      description:
          'Spot 5 high-precision details under time pressure in this sunlit window cafe.',
      imageAssetA:
          'assets/images/spot_difference/hard/level_12_window_cafe/image_A.jpg',
      imageAssetB:
          'assets/images/spot_difference/hard/level_12_window_cafe/image_B.jpg',
      imageWidth: 860,
      imageHeight: 753,
      differences: [
        DifferenceTarget(
          id: 'shelf_mug',
          description: 'Heart symbol removed from middle-shelf white mug',
          x: 0.646,
          y: 0.343,
          radius: 0.050,
        ),
        DifferenceTarget(
          id: 'wall_painting',
          description:
              'Framed wall art changed from daytime sun to crescent moon',
          x: 0.930,
          y: 0.238,
          radius: 0.060,
        ),
        DifferenceTarget(
          id: 'counter_cake',
          description: 'Display case slice changed from vanilla to chocolate',
          x: 0.935,
          y: 0.485,
          radius: 0.060,
        ),
        DifferenceTarget(
          id: 'table_book',
          description: 'Closed book on table changed from navy blue to red',
          x: 0.665,
          y: 0.781,
          radius: 0.055,
        ),
        DifferenceTarget(
          id: 'right_cushion',
          description: 'Yellow backrest pillow added on right wooden chair',
          x: 0.829,
          y: 0.821,
          radius: 0.060,
        ),
      ],
    ),
    SpotDifferenceChallenge(
      id: 'level_13',
      levelNumber: 13,
      title: 'Garden Patio Bakery',
      themeTag: 'Cafe',
      difficulty: SpotDifferenceDifficulty.hard,
      description:
          'Find 4 subtle hard-mode changes before the 40-second clock runs out.',
      imageAssetA:
          'assets/images/spot_difference/hard/level_13_garden_cafe/image_A.jpg',
      imageAssetB:
          'assets/images/spot_difference/hard/level_13_garden_cafe/image_B.jpg',
      imageWidth: 860,
      imageHeight: 748,
      differences: [
        DifferenceTarget(
          id: 'shelf_painting',
          description:
              'Shelf framed picture changed from yellow sun to snowy mountain',
          x: 0.254,
          y: 0.291,
          radius: 0.055,
        ),
        DifferenceTarget(
          id: 'chalk_heart',
          description: 'White heart symbol added on chalkboard coffee cup',
          x: 0.572,
          y: 0.282,
          radius: 0.055,
        ),
        DifferenceTarget(
          id: 'cupcake_purple',
          description: 'Middle cupcake frosting changed from vanilla to purple',
          x: 0.674,
          y: 0.488,
          radius: 0.055,
        ),
        DifferenceTarget(
          id: 'table_notebook',
          description: 'Notebook on wooden table changed from blue to red',
          x: 0.489,
          y: 0.823,
          radius: 0.065,
        ),
      ],
    ),
  ];

  static List<SpotDifferenceChallenge> getAllChallenges() =>
      List<SpotDifferenceChallenge>.unmodifiable(_challenges);

  static SpotDifferenceChallenge getChallengeById(String id) {
    return _challenges.firstWhere(
      (c) => c.id == id,
      orElse: () => _challenges.first,
    );
  }

  static List<SpotDifferenceChallenge> getChallengesByDifficulty(
    SpotDifferenceDifficulty difficulty,
  ) {
    return List<SpotDifferenceChallenge>.unmodifiable(
      _challenges.where((c) => c.difficulty == difficulty),
    );
  }

  /// Returns missing level numbers for a specific difficulty mode (e.g. [4, 5]).
  static List<int> missingLevelNumbersFor(SpotDifferenceDifficulty difficulty) {
    final slot = difficultyLevelSlots[difficulty];
    if (slot == null) return const [];
    final available = _challenges
        .where((c) => c.difficulty == difficulty)
        .map((c) => c.levelNumber)
        .toSet();
    return [
      for (var lvl = slot.$1; lvl <= slot.$2; lvl++)
        if (!available.contains(lvl)) lvl,
    ];
  }

  /// All level numbers missing across Easy (1-5), Medium (6-10), Hard (11-15).
  static List<int> get missingLevelNumbers => [
    for (final diff in SpotDifferenceDifficulty.values)
      ...missingLevelNumbersFor(diff),
  ];

  static SpotDifferenceChallenge getRandomChallenge({
    SpotDifferenceDifficulty? difficulty,
    Set<String> excludeIds = const {},
    Random? random,
  }) {
    final byDifficulty = difficulty == null
        ? _challenges
        : getChallengesByDifficulty(difficulty);
    final filtered = excludeIds.isEmpty
        ? byDifficulty
        : byDifficulty.where((c) => !excludeIds.contains(c.id)).toList();
    final effective = filtered.isNotEmpty
        ? filtered
        : (byDifficulty.isNotEmpty ? byDifficulty : _challenges);
    final rng = random ?? Random();
    return effective[rng.nextInt(effective.length)];
  }
}
