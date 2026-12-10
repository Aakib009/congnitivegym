import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/daily_workout.dart';
import '../services/sound_service.dart';
import '../utils/app_colors.dart';

/// Action selected by the player inside the unified pause modal.
enum GamePauseAction { resume, restart, exit }

/// Displays a standardized tactical pause dialog across timed Cognitive Gym games.
Future<GamePauseAction> showGamePauseDialog(
  BuildContext context, {
  required String gameTitle,
  String? subtitle,
}) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final result = await showDialog<GamePauseAction>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) {
      final accent = isDark ? AppColors.brandLime : AppColors.primaryLimeLight;
      return AlertDialog(
        title: Row(
          children: [
            Icon(Icons.pause_circle_outline_rounded, color: accent, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '$gameTitle Paused',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.barlowCondensed(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              subtitle ??
                  'Timers are suspended while paused. Choose an option to continue.',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                color: isDark
                    ? AppColors.textSecondary
                    : AppColors.textSecondaryLight,
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: () {
                SoundService.instance.playPop();
                Navigator.of(ctx).pop(GamePauseAction.resume);
              },
              icon: const Icon(Icons.play_arrow_rounded, size: 18),
              label: const Text('Resume'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () {
                SoundService.instance.playPop();
                Navigator.of(ctx).pop(GamePauseAction.restart);
              },
              icon: const Icon(Icons.replay_rounded, size: 18),
              label: const Text('Restart Run'),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () {
                SoundService.instance.playPop();
                Navigator.of(ctx).pop(GamePauseAction.exit);
              },
              icon: const Icon(
                Icons.exit_to_app_rounded,
                size: 18,
                color: AppColors.errorRed,
              ),
              label: Text(
                'Quit to Games',
                style: GoogleFonts.barlowCondensed(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.errorRed,
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
  return result ?? GamePauseAction.resume;
}

/// Compact live combo counter pill shown during active rounds.
class ComboBadge extends StatelessWidget {
  final int combo;
  final String label;

  const ComboBadge({
    super.key,
    required this.combo,
    this.label = 'COMBO',
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final active = combo >= 2;
    final color = active
        ? (combo >= 5 ? AppColors.mathYellow : AppColors.brandLime)
        : (isDark ? AppColors.textMuted : AppColors.textMutedLight);
    final effectiveColor = !isDark && active ? AppColors.primaryLimeLight : color;

    return TweenAnimationBuilder<double>(
      key: ValueKey('combo-pop-$combo'),
      tween: Tween<double>(begin: active ? 1.18 : 1.0, end: 1.0),
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutBack,
      builder: (context, scale, child) {
        return Transform.scale(scale: scale, child: child);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active
              ? effectiveColor.withAlpha(isDark ? 32 : 20)
              : (isDark
                  ? AppColors.surfaceContainerHigh
                  : AppColors.groundLight),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: active
                ? effectiveColor
                : (isDark
                    ? AppColors.borderSubtle
                    : AppColors.borderLightClean),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              active
                  ? Icons.local_fire_department_rounded
                  : Icons.bolt_outlined,
              size: 14,
              color: effectiveColor,
            ),
            const SizedBox(width: 4),
            Text(
              '$label x$combo',
              style: GoogleFonts.spaceGrotesk(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: effectiveColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Celebratory banner shown on game result views when the player sets a record.
class PersonalBestBanner extends StatelessWidget {
  final PersonalBestDiff diff;

  const PersonalBestBanner({super.key, required this.diff});

  @override
  Widget build(BuildContext context) {
    if (!diff.hasAnyRecord) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent =
        isDark ? AppColors.mathYellow : AppColors.accentYellowLight;

    final tags = <String>[
      if (diff.isNewBestScore) 'HIGH SCORE',
      if (diff.isNewBlitzRecord) 'BLITZ RECORD',
      if (diff.isNewBestAccuracy) 'PEAK ACCURACY',
      if (diff.isNewBestCombo) 'MAX COMBO',
      if (diff.isNewFastestTime) 'FASTEST CLEAR',
    ];

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: accent.withAlpha(isDark ? 28 : 18),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withAlpha(160), width: 1.2),
      ),
      child: Row(
        children: [
          Icon(Icons.emoji_events_rounded, color: accent, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'NEW PERSONAL RECORD',
                  style: GoogleFonts.barlowCondensed(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: accent,
                  ),
                ),
                Text(
                  tags.join(' • '),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? AppColors.textPrimary
                        : AppColors.textPrimaryLight,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
