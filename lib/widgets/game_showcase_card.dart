import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../constants/game_catalog.dart';
import '../services/personal_best_service.dart';
import '../services/sound_service.dart';
import '../utils/app_colors.dart';

/// Illustrated, hover-responsive Obsidian game card shared by Home & Games Hub.
///
/// Architectural invariant preserved for tests: `game.title` has the outer
/// `Container` (`ValueKey('game-card-${game.cardId}')`) as its closest
/// `Container` ancestor (internal styling uses `DecoratedBox`/`ClipRRect`).
class GameShowcaseCard extends StatefulWidget {
  final CognitiveGameMeta game;
  final VoidCallback onLaunch;
  final bool useActionLabelButton;
  final double bannerHeight;

  const GameShowcaseCard({
    super.key,
    required this.game,
    required this.onLaunch,
    this.useActionLabelButton = true,
    this.bannerHeight = 112,
  });

  @override
  State<GameShowcaseCard> createState() => _GameShowcaseCardState();
}

class _GameShowcaseCardState extends State<GameShowcaseCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final game = widget.game;
    final pb = PersonalBestService.instance.getRecord(game.exerciseType);
    final footerText = pb.playCount > 0
        ? (game.exerciseType == 'sequence_master' && pb.bestBlitzScore > 0
            ? 'Best ${pb.bestScore.round()}% • Blitz ${pb.bestBlitzScore}'
            : 'Best ${pb.bestScore.round()}% • ${pb.playCount} runs')
        : game.modeTag;

    final cardBg = isDark ? AppColors.cardDark : AppColors.cardLight;
    final baseBorder =
        isDark ? AppColors.borderSubtle : AppColors.borderLightClean;
    final activeBorder = game.accentColor.withAlpha(isDark ? 165 : 190);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedScale(
        scale: _hovered ? 1.01 : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        child: Container(
          key: ValueKey('game-card-${game.cardId}'),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _hovered ? activeBorder : baseBorder,
              width: _hovered ? 1.4 : 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: _hovered
                    ? game.accentColor.withAlpha(isDark ? 26 : 22)
                    : Colors.black.withAlpha(isDark ? 40 : 12),
                blurRadius: _hovered ? 14 : 6,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              onTap: () {
                SoundService.instance.playTap();
                widget.onLaunch();
              },
              borderRadius: BorderRadius.circular(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Top visual banner (artwork image or custom geometric pattern)
                      ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(13),
                        ),
                        child: SizedBox(
                          height: widget.bannerHeight,
                          width: double.infinity,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (game.coverAsset != null)
                                Image.asset(
                                  game.coverAsset!,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => _PatternFallbackArt(
                                    accent: game.accentColor,
                                    isDark: isDark,
                                  ),
                                )
                              else
                                CustomPaint(
                                  painter: _SequenceLatticePainter(
                                    accent: game.accentColor,
                                    isDark: isDark,
                                  ),
                                ),
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.black.withAlpha(35),
                                      (isDark
                                              ? AppColors.cardDark
                                              : const Color(0xFF0F172A))
                                          .withAlpha(isDark ? 225 : 155),
                                    ],
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 10,
                                left: 10,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: Colors.black.withAlpha(155),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: game.accentColor.withAlpha(140),
                                      width: 0.8,
                                    ),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          game.icon,
                                          size: 12,
                                          color: game.accentColor,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          game.category.toUpperCase(),
                                          style: GoogleFonts.barlowCondensed(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 0.6,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 10,
                                right: 10,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: Colors.black.withAlpha(145),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 3,
                                    ),
                                    child: Text(
                                      game.durationTag,
                                      style: GoogleFonts.spaceGrotesk(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white.withAlpha(230),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Card Title & Description (no inner Container wrapping game.title)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              game.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.barlowCondensed(
                                fontSize: 19,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.2,
                                color: isDark
                                    ? AppColors.textPrimary
                                    : AppColors.textPrimaryLight,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              game.subtitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                height: 1.38,
                                color: isDark
                                    ? AppColors.textSecondary
                                    : AppColors.textSecondaryLight,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  // Bottom Footer Metadata + Action CTA
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border(
                          top: BorderSide(
                            color: isDark
                                ? AppColors.borderSubtle
                                : AppColors.borderLightClean,
                          ),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                footerText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.spaceGrotesk(
                                  fontSize: 11,
                                  fontWeight: pb.playCount > 0
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: pb.playCount > 0
                                      ? AppColors.accentEmerald
                                      : (isDark
                                          ? AppColors.textMuted
                                          : AppColors.textMutedLight),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              onPressed: () {
                                SoundService.instance.playTap();
                                widget.onLaunch();
                              },
                              style: FilledButton.styleFrom(
                                backgroundColor: isDark
                                    ? (_hovered
                                        ? AppColors.brandLime
                                        : AppColors.surfaceRaised)
                                    : (_hovered
                                        ? AppColors.primaryLimeLight
                                        : AppColors.textPrimaryLight),
                                foregroundColor: isDark
                                    ? (_hovered
                                        ? const Color(0xFF0C0E12)
                                        : AppColors.textPrimary)
                                    : Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 7,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    widget.useActionLabelButton
                                        ? game.actionLabel
                                        : 'Start',
                                    style: GoogleFonts.barlowCondensed(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.3,
                                    ),
                                  ),
                                  const SizedBox(width: 3),
                                  const Icon(Icons.arrow_forward_rounded, size: 13),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PatternFallbackArt extends StatelessWidget {
  final Color accent;
  final bool isDark;

  const _PatternFallbackArt({required this.accent, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _SequenceLatticePainter(accent: accent, isDark: isDark),
    );
  }
}

/// Custom vector lattice artwork for Sequence Master cards and asset fallbacks.
class _SequenceLatticePainter extends CustomPainter {
  final Color accent;
  final bool isDark;

  const _SequenceLatticePainter({required this.accent, required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()
      ..color = isDark ? const Color(0xFF10131A) : const Color(0xFF1A2232);
    canvas.drawRect(Offset.zero & size, bg);

    // Subtle geometric lattice grid
    final gridPaint = Paint()
      ..color = Colors.white.withAlpha(14)
      ..strokeWidth = 1;
    const step = 24.0;
    for (double x = 0; x <= size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y <= size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Connected node arc illustrating escalating sequence steps
    final nodes = <Offset>[
      Offset(size.width * 0.16, size.height * 0.68),
      Offset(size.width * 0.36, size.height * 0.42),
      Offset(size.width * 0.56, size.height * 0.56),
      Offset(size.width * 0.78, size.height * 0.28),
    ];

    final path = Path()..moveTo(nodes.first.dx, nodes.first.dy);
    for (var i = 1; i < nodes.length; i++) {
      path.lineTo(nodes[i].dx, nodes[i].dy);
    }

    final connectorPaint = Paint()
      ..color = accent.withAlpha(185)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;
    canvas.drawPath(path, connectorPaint);

    for (var i = 0; i < nodes.length; i++) {
      final isMissing = i == nodes.length - 1;
      final fill = Paint()
        ..color = isMissing ? AppColors.brandLime : const Color(0xFF1E2430);
      final ring = Paint()
        ..color = isMissing ? AppColors.brandLime : accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;
      final r = isMissing ? 13.0 : 9.0;
      canvas.drawCircle(nodes[i], r, fill);
      canvas.drawCircle(nodes[i], r, ring);

      if (isMissing) {
        final dot = Paint()..color = const Color(0xFF0C0E12);
        canvas.drawCircle(nodes[i], 3.5, dot);
      } else {
        final inner = Paint()..color = accent.withAlpha(200);
        canvas.drawCircle(nodes[i], math.max(3, r * 0.35), inner);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SequenceLatticePainter oldDelegate) =>
      oldDelegate.accent != accent || oldDelegate.isDark != isDark;
}
