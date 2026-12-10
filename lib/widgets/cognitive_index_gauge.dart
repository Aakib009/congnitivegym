import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/daily_workout.dart';
import '../utils/app_colors.dart';
import 'gym_card.dart';

/// Signature obsidian 240-degree segmented telemetry gauge showing Cognitive Index (0..1000),
/// tier badge, 3 breakdown meters, and single next-target action CTA.
class CognitiveIndexGauge extends StatelessWidget {
  final CognitiveRatingSummary rating;
  final VoidCallback onTrainRecommended;

  const CognitiveIndexGauge({
    super.key,
    required this.rating,
    required this.onTrainRecommended,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final lime = isDark ? AppColors.brandLime : AppColors.primaryLimeLight;
    final progress = (rating.rating / 1000.0).clamp(0.0, 1.0);

    return GymCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'COGNITIVE INDEX',
                style: GoogleFonts.barlowCondensed(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.7,
                  color: isDark ? AppColors.textMuted : AppColors.textMutedLight,
                ),
              ),
              const Spacer(),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: lime.withAlpha(isDark ? 26 : 18),
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: lime.withAlpha(100)),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  child: Text(
                    rating.tierLabel.toUpperCase(),
                    style: GoogleFonts.barlowCondensed(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                      color: lime,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Centered segmented orbital index gauge
          Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: progress),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutCubic,
              builder: (context, animatedProgress, _) {
                return SizedBox(
                  width: 176,
                  height: 124,
                  child: CustomPaint(
                    painter: _SegmentedIndexGaugePainter(
                      progress: animatedProgress,
                      activeColor: lime,
                      trackColor: isDark
                          ? AppColors.surfaceContainerHighest
                          : AppColors.borderLightClean,
                    ),
                    child: Align(
                      alignment: const Alignment(0, 0.35),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${(animatedProgress * 1000).round()}',
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 34,
                              fontWeight: FontWeight.w700,
                              height: 1.0,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              color: isDark
                                  ? AppColors.textPrimary
                                  : AppColors.textPrimaryLight,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '/ 1000 PTS',
                            style: GoogleFonts.barlowCondensed(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.6,
                              color: isDark
                                  ? AppColors.textMuted
                                  : AppColors.textMutedLight,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 12),
          _buildMiniMetricBar(
            'Balance',
            rating.domainBalancePercent,
            AppColors.memoryBlue,
            isDark,
          ),
          const SizedBox(height: 6),
          _buildMiniMetricBar(
            'Quality',
            rating.accuracyPercent,
            lime,
            isDark,
          ),
          const SizedBox(height: 6),
          _buildMiniMetricBar(
            'Consistency',
            rating.consistencyPercent,
            AppColors.mathYellow,
            isDark,
          ),
          const SizedBox(height: 12),
          Text(
            rating.coachingTip,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11,
              height: 1.4,
              color: isDark
                  ? AppColors.textSecondary
                  : AppColors.textSecondaryLight,
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: onTrainRecommended,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(double.infinity, 36),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.bolt_rounded, size: 16),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Train ${rating.recommendedGameTitle} →',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniMetricBar(
    String label,
    int percent,
    Color color,
    bool isDark,
  ) {
    return Row(
      children: [
        SizedBox(
          width: 78,
          child: Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11,
              color: isDark
                  ? AppColors.textSecondary
                  : AppColors.textSecondaryLight,
            ),
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: (percent / 100.0).clamp(0.0, 1.0),
              minHeight: 5,
              backgroundColor: isDark
                  ? AppColors.surfaceContainerHighest
                  : AppColors.borderLightClean,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 34,
          child: Text(
            '$percent%',
            textAlign: TextAlign.end,
            style: GoogleFonts.spaceGrotesk(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: isDark
                  ? AppColors.textPrimary
                  : AppColors.textPrimaryLight,
            ),
          ),
        ),
      ],
    );
  }
}

class _SegmentedIndexGaugePainter extends CustomPainter {
  final double progress;
  final Color activeColor;
  final Color trackColor;

  const _SegmentedIndexGaugePainter({
    required this.progress,
    required this.activeColor,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.72);
    final radius = math.min(size.width * 0.44, size.height * 0.62);
    const totalSegments = 24;
    const startAngle = math.pi * 0.85;
    const sweepTotal = math.pi * 1.3;
    const gapRadians = 0.032;
    final segSweep = (sweepTotal / totalSegments) - gapRadians;
    final filledSegments = (progress * totalSegments).round();

    for (var i = 0; i < totalSegments; i++) {
      final isFilled = i < filledSegments && progress > 0;
      final a = startAngle + i * (segSweep + gapRadians);
      final paint = Paint()
        ..color = isFilled
            ? Color.lerp(AppColors.memoryBlue, activeColor, i / totalSegments)!
            : trackColor
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = isFilled ? 8.0 : 6.0;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        a,
        segSweep,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SegmentedIndexGaugePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.trackColor != trackColor;
}
