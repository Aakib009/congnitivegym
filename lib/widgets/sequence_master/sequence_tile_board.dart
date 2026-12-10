import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/sequence_engine_models.dart';
import '../../utils/app_colors.dart';

/// UI theme metadata helpers for [SequenceGameMode] and [SequenceGameDifficulty].
extension SequenceModeUiExt on SequenceGameMode {
  IconData get icon {
    switch (this) {
      case SequenceGameMode.colorSequence:
        return Icons.palette_rounded;
      case SequenceGameMode.numberRecall:
        return Icons.dialpad_rounded;
      case SequenceGameMode.shapeSequence:
        return Icons.category_rounded;
      case SequenceGameMode.reverseRecall:
        return Icons.swap_horiz_rounded;
      case SequenceGameMode.speedChallenge:
        return Icons.bolt_rounded;
    }
  }

  Color accentColor({required bool isDark}) {
    switch (this) {
      case SequenceGameMode.colorSequence:
        return AppColors.logicPink;
      case SequenceGameMode.numberRecall:
        return AppColors.memoryBlue;
      case SequenceGameMode.shapeSequence:
        return AppColors.puzzleGreen;
      case SequenceGameMode.reverseRecall:
        return isDark ? AppColors.mathYellow : AppColors.accentYellowLight;
      case SequenceGameMode.speedChallenge:
        return AppColors.eventOrange;
    }
  }
}

extension SequenceDifficultyUiExt on SequenceGameDifficulty {
  Color badgeColor({required bool isDark}) {
    switch (this) {
      case SequenceGameDifficulty.easy:
        return AppColors.accentEmerald;
      case SequenceGameDifficulty.medium:
        return AppColors.memoryBlue;
      case SequenceGameDifficulty.hard:
        return isDark ? AppColors.mathYellow : AppColors.accentYellowLight;
      case SequenceGameDifficulty.expert:
        return AppColors.errorRed;
    }
  }
}

/// Custom vector shape painter rendering high-contrast geometric glyphs for
/// Shape Sequence, Reverse Recall, and color-accessible tiles.
class SequenceShapePainter extends CustomPainter {
  final SequenceShapeKind shape;
  final Color color;
  final bool filled;

  const SequenceShapePainter({
    required this.shape,
    required this.color,
    this.filled = true,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = min(size.width, size.height) * 0.40;
    final fillPaint = Paint()
      ..color = filled ? color.withAlpha(220) : Colors.transparent
      ..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeJoin = StrokeJoin.round;

    Path path;
    switch (shape) {
      case SequenceShapeKind.circle:
        if (filled) canvas.drawCircle(center, r, fillPaint);
        canvas.drawCircle(center, r, strokePaint);
        return;
      case SequenceShapeKind.square:
        final rect = Rect.fromCenter(
          center: center,
          width: r * 1.75,
          height: r * 1.75,
        );
        final rRect = RRect.fromRectAndRadius(rect, const Radius.circular(6));
        if (filled) canvas.drawRRect(rRect, fillPaint);
        canvas.drawRRect(rRect, strokePaint);
        return;
      case SequenceShapeKind.triangle:
        path = Path()
          ..moveTo(center.dx, center.dy - r)
          ..lineTo(center.dx + r * 0.94, center.dy + r * 0.78)
          ..lineTo(center.dx - r * 0.94, center.dy + r * 0.78)
          ..close();
        break;
      case SequenceShapeKind.diamond:
        path = Path()
          ..moveTo(center.dx, center.dy - r * 1.04)
          ..lineTo(center.dx + r * 0.92, center.dy)
          ..lineTo(center.dx, center.dy + r * 1.04)
          ..lineTo(center.dx - r * 0.92, center.dy)
          ..close();
        break;
      case SequenceShapeKind.star:
        path = _polygonStarPath(
          center,
          outer: r * 1.05,
          inner: r * 0.46,
          pts: 5,
        );
        break;
      case SequenceShapeKind.hexagon:
        path = _regularPolygonPath(center, radius: r, sides: 6);
        break;
    }

    if (filled) canvas.drawPath(path, fillPaint);
    canvas.drawPath(path, strokePaint);
  }

  Path _regularPolygonPath(
    Offset center, {
    required double radius,
    required int sides,
  }) {
    final path = Path();
    for (var i = 0; i < sides; i++) {
      final angle = -pi / 2 + (2 * pi * i / sides);
      final pt = Offset(
        center.dx + radius * cos(angle),
        center.dy + radius * sin(angle),
      );
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();
    return path;
  }

  Path _polygonStarPath(
    Offset center, {
    required double outer,
    required double inner,
    required int pts,
  }) {
    final path = Path();
    final total = pts * 2;
    for (var i = 0; i < total; i++) {
      final radius = i.isEven ? outer : inner;
      final angle = -pi / 2 + (pi * i / pts);
      final pt = Offset(
        center.dx + radius * cos(angle),
        center.dy + radius * sin(angle),
      );
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();
    return path;
  }

  @override
  bool shouldRepaint(covariant SequenceShapePainter oldDelegate) {
    return oldDelegate.shape != shape ||
        oldDelegate.color != color ||
        oldDelegate.filled != filled;
  }
}

/// Interactive tile board adapted cleanly for every Sequence Master mode.
class SequenceTileBoard extends StatelessWidget {
  final SequenceGameMode mode;
  final List<SequenceTileSpec> tiles;
  final int? highlightedTileId;
  final int? lastTappedTileId;
  final bool? lastTapWasCorrect;
  final bool canAcceptInput;
  final ValueChanged<int> onTileTap;

  const SequenceTileBoard({
    super.key,
    required this.mode,
    required this.tiles,
    required this.highlightedTileId,
    required this.lastTappedTileId,
    required this.lastTapWasCorrect,
    required this.canAcceptInput,
    required this.onTileTap,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isNumberGrid = mode == SequenceGameMode.numberRecall;
        final isWide = constraints.maxWidth >= 600;
        final cols = isNumberGrid ? 3 : (isWide ? 3 : 2);
        final rows = (tiles.length / cols).ceil();
        const spacing = 12.0;

        // Compute responsive cell aspect ratio cleanly so board fits comfortably
        // without overflowing or crowding narrow phones.
        final cellWidth = (constraints.maxWidth - spacing * (cols - 1)) / cols;
        final maxBoardHeight = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : (isNumberGrid ? 340.0 : 280.0);
        final targetCellHeight =
            ((maxBoardHeight - spacing * (rows - 1)) / rows).clamp(
              68.0,
              isWide ? 140.0 : 122.0,
            );
        final childAspectRatio = (cellWidth / targetCellHeight).clamp(
          0.85,
          2.2,
        );

        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: isNumberGrid ? 420 : (isWide ? 620 : 420),
            ),
            child: GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols,
                mainAxisSpacing: spacing,
                crossAxisSpacing: spacing,
                childAspectRatio: childAspectRatio,
              ),
              itemCount: tiles.length,
              itemBuilder: (context, idx) {
                final tile = tiles[idx];
                final isHighlighted = highlightedTileId == tile.id;
                final isRecentlyTapped = lastTappedTileId == tile.id;

                return _SequenceInteractiveTile(
                  key: ValueKey('seq-tile-${tile.id}'),
                  mode: mode,
                  tile: tile,
                  isHighlighted: isHighlighted,
                  isFeedbackHit: isRecentlyTapped && lastTapWasCorrect == true,
                  isFeedbackMiss:
                      isRecentlyTapped && lastTapWasCorrect == false,
                  enabled: canAcceptInput,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onTileTap(tile.id);
                  },
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _SequenceInteractiveTile extends StatelessWidget {
  final SequenceGameMode mode;
  final SequenceTileSpec tile;
  final bool isHighlighted;
  final bool isFeedbackHit;
  final bool isFeedbackMiss;
  final bool enabled;
  final VoidCallback onTap;

  const _SequenceInteractiveTile({
    super.key,
    required this.mode,
    required this.tile,
    required this.isHighlighted,
    required this.isFeedbackHit,
    required this.isFeedbackMiss,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final tileAccent = Color(tile.argbColor);

    Color bgColor;
    Color borderColor;
    double borderWidth;

    if (mode == SequenceGameMode.colorSequence) {
      bgColor = isHighlighted
          ? tileAccent
          : tileAccent.withAlpha(isDark ? 95 : 135);
      borderColor = isHighlighted
          ? (isDark ? Colors.white : AppColors.textPrimaryLight)
          : tileAccent.withAlpha(isDark ? 210 : 230);
      borderWidth = isHighlighted ? 3.0 : 1.5;
    } else {
      final baseCard = isDark ? AppColors.surfaceRaised : AppColors.cardLight;
      final baseBorder = isDark
          ? AppColors.borderDarkStrong
          : AppColors.borderLightStrong;
      bgColor = isHighlighted
          ? tileAccent.withAlpha(isDark ? 70 : 42)
          : (isFeedbackMiss
                ? AppColors.errorRed.withAlpha(32)
                : (isFeedbackHit
                      ? AppColors.accentEmerald.withAlpha(24)
                      : baseCard));
      borderColor = isHighlighted
          ? tileAccent
          : (isFeedbackMiss
                ? AppColors.errorRed
                : (isFeedbackHit ? AppColors.accentEmerald : baseBorder));
      borderWidth = isHighlighted || isFeedbackMiss ? 2.5 : 1.25;
    }

    final fgColor = mode == SequenceGameMode.colorSequence
        ? Colors.white
        : (isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight);

    return Semantics(
      button: true,
      enabled: enabled,
      label: '${mode.shortLabel} tile ${tile.label}',
      child: AnimatedScale(
        duration: const Duration(milliseconds: 120),
        scale: isHighlighted ? 1.04 : 1.0,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: enabled ? onTap : null,
            borderRadius: BorderRadius.circular(14),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 130),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor, width: borderWidth),
              ),
              child: _buildTileContent(tileAccent, fgColor, isDark),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTileContent(Color tileAccent, Color fgColor, bool isDark) {
    switch (mode) {
      case SequenceGameMode.colorSequence:
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                tile.shortCode,
                style: GoogleFonts.rajdhani(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              Text(
                tile.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Colors.white.withAlpha(235),
                ),
              ),
            ],
          ),
        );

      case SequenceGameMode.numberRecall:
        return Center(
          child: Text(
            tile.label,
            style: GoogleFonts.rajdhani(
              fontSize: 32,
              fontWeight: FontWeight.w800,
              color: isHighlighted ? tileAccent : fgColor,
            ),
          ),
        );

      case SequenceGameMode.shapeSequence:
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 40,
              height: 40,
              child: CustomPaint(
                painter: SequenceShapePainter(
                  shape: tile.shape ?? SequenceShapeKind.circle,
                  color: tileAccent,
                  filled: isHighlighted,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              tile.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: fgColor,
              ),
            ),
          ],
        );

      case SequenceGameMode.reverseRecall:
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 30,
              height: 30,
              child: CustomPaint(
                painter: SequenceShapePainter(
                  shape: tile.shape ?? SequenceShapeKind.circle,
                  color: tileAccent,
                  filled: isHighlighted,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              tile.label,
              style: GoogleFonts.rajdhani(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: fgColor,
              ),
            ),
          ],
        );

      case SequenceGameMode.speedChallenge:
        return Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: tileAccent.withAlpha(isHighlighted ? 90 : 28),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: tileAccent.withAlpha(140)),
            ),
            child: Text(
              tile.shortCode,
              style: GoogleFonts.rajdhani(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: isHighlighted ? Colors.white : tileAccent,
              ),
            ),
          ),
        );
    }
  }
}
