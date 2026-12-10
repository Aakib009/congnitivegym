import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/sequence_master.dart';
import '../routes/app_router.dart';
import '../services/progress_service.dart';
import '../services/sequence_master_service.dart';
import '../services/sound_service.dart';
import '../utils/app_colors.dart';
import 'gym_card.dart';
import 'tactile_fx.dart';

/// Live interactive 1-round micro pattern challenge rendered directly on HomeScreen.
/// Delivers immediate arcade feedback (+5 XP per hit + streak chime) and a 1-tap
/// escalation path into full 60s Blitz Survival.
class QuickPatternWarmupCard extends StatefulWidget {
  const QuickPatternWarmupCard({super.key});

  @override
  State<QuickPatternWarmupCard> createState() => _QuickPatternWarmupCardState();
}

class _QuickPatternWarmupCardState extends State<QuickPatternWarmupCard> {
  final FloatingBurstController _burstController = FloatingBurstController();
  late final Random _rng = Random(42);
  late SequenceMasterQuestion _question;

  int _round = 1;
  int _streak = 0;
  int _shakeCounter = 0;
  int? _selectedIndex;
  bool _resolved = false;
  Timer? _advanceTimer;

  @override
  void initState() {
    super.initState();
    _question = _nextQuestion();
  }

  SequenceMasterQuestion _nextQuestion() {
    final diff = _streak >= 4
        ? SequenceMasterDifficulty.hard
        : (_streak >= 2
            ? SequenceMasterDifficulty.medium
            : SequenceMasterDifficulty.easy);
    return SequenceMasterService.generateProceduralQuestion(
      difficulty: diff,
      random: _rng,
      sequenceIndex: _round,
    );
  }

  Future<void> _onOptionTap(int idx) async {
    if (_resolved) return;
    final chosen = _question.options[idx];
    final isCorrect = chosen == _question.correctAnswer;

    setState(() {
      _selectedIndex = idx;
      _resolved = true;
      if (isCorrect) {
        _streak += 1;
      } else {
        _streak = 0;
        _shakeCounter += 1;
      }
    });

    if (isCorrect) {
      SoundService.instance.playComboHit(_streak);
      _burstController.emit(
        '+5 XP • ${_streak}x PULSE',
        color: AppColors.brandLime,
        icon: Icons.bolt_rounded,
      );
      await ProgressService.instance.recordCustomExerciseReward(
        xp: 5,
        exercisesCompleted: 0,
        idempotencyKey:
            'quick_pulse_${_round}_${DateTime.now().millisecondsSinceEpoch}',
      );
    } else {
      SoundService.instance.playErrorBuzz();
      _burstController.emit(
        'MISS • STREAK RESET',
        color: AppColors.errorRed,
        icon: Icons.close_rounded,
      );
    }

    _advanceTimer?.cancel();
    _advanceTimer = Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      setState(() {
        _round += 1;
        _selectedIndex = null;
        _resolved = false;
        _question = _nextQuestion();
      });
    });
  }

  @override
  void dispose() {
    _advanceTimer?.cancel();
    _burstController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final lime = isDark ? AppColors.brandLime : AppColors.primaryLimeLight;
    final hairline =
        isDark ? AppColors.borderSubtle : AppColors.borderLightClean;
    final tileBg =
        isDark ? AppColors.surfaceContainerLowest : AppColors.groundLight;

    return FloatingBurstHost(
      controller: _burstController,
      child: ShakeErrorBox(
        shakeTrigger: _shakeCounter,
        child: GymCard(
          padding: const EdgeInsets.all(16),
          borderColor: _resolved && _streak > 0
              ? lime.withAlpha(160)
              : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header strip
              Row(
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: lime,
                      shape: BoxShape.circle,
                    ),
                    child: const SizedBox(width: 7, height: 7),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Live brain pulse',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.barlowCondensed(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? AppColors.textPrimary
                            : AppColors.textPrimaryLight,
                      ),
                    ),
                  ),
                  if (_streak > 0) ...[
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: lime.withAlpha(isDark ? 30 : 22),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: lime.withAlpha(130)),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        child: Text(
                          'STREAK ${_streak}x',
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: lime,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  TextButton(
                    onPressed: () {
                      SoundService.instance.playNavigation();
                      context.push(AppRouter.sequenceMasterRoute);
                    },
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      'Full Arena →',
                      style: GoogleFonts.barlowCondensed(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: lime,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                _question.prompt,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  color: isDark
                      ? AppColors.textSecondary
                      : AppColors.textSecondaryLight,
                ),
              ),
              const SizedBox(height: 12),

              // Sequence tiles
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (var i = 0; i < _question.sequence.length; i++)
                      Padding(
                        padding: EdgeInsets.only(
                          right: i == _question.sequence.length - 1 ? 0 : 8,
                        ),
                        child: _buildSequenceToken(
                          token: _question.sequence[i],
                          isDark: isDark,
                          lime: lime,
                          tileBg: tileBg,
                          hairline: hairline,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // 4 Tactile answer buttons (2x2 on narrow, 4-across on wide)
              LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 520;
                  if (wide) {
                    return Row(
                      children: [
                        for (var i = 0; i < _question.options.length; i++) ...[
                          Expanded(
                            child: _buildAnswerOption(i, isDark, lime, hairline),
                          ),
                          if (i != _question.options.length - 1)
                            const SizedBox(width: 8),
                        ],
                      ],
                    );
                  }
                  return Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _buildAnswerOption(0, isDark, lime, hairline),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _buildAnswerOption(1, isDark, lime, hairline),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _buildAnswerOption(2, isDark, lime, hairline),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _buildAnswerOption(3, isDark, lime, hairline),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSequenceToken({
    required String token,
    required bool isDark,
    required Color lime,
    required Color tileBg,
    required Color hairline,
  }) {
    final isBlank = token.contains('?');
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isBlank ? lime.withAlpha(isDark ? 32 : 20) : tileBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isBlank ? lime : hairline,
          width: isBlank ? 1.4 : 1.0,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Text(
          token,
          style: GoogleFonts.spaceGrotesk(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: isBlank
                ? lime
                : (isDark
                    ? AppColors.textPrimary
                    : AppColors.textPrimaryLight),
          ),
        ),
      ),
    );
  }

  Widget _buildAnswerOption(
    int idx,
    bool isDark,
    Color lime,
    Color hairline,
  ) {
    final optionText = _question.options[idx];
    final isChosen = _selectedIndex == idx;
    final isCorrectOption = optionText == _question.correctAnswer;

    Color bg = isDark ? AppColors.surfaceRaised : AppColors.groundLight;
    Color border = hairline;
    Color textColor =
        isDark ? AppColors.textPrimary : AppColors.textPrimaryLight;

    if (_resolved) {
      if (isCorrectOption) {
        bg = AppColors.accentEmerald.withAlpha(isDark ? 55 : 35);
        border = AppColors.accentEmerald;
        textColor = AppColors.accentEmerald;
      } else if (isChosen) {
        bg = AppColors.errorRed.withAlpha(isDark ? 55 : 35);
        border = AppColors.errorRed;
        textColor = AppColors.errorRed;
      }
    }

    return TactileScaleButton(
      key: ValueKey('warmup-option-$idx'),
      onPressed: _resolved ? null : () => _onOptionTap(idx),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: border, width: 1.2),
        ),
        child: Center(
          child: Text(
            optionText,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.spaceGrotesk(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
        ),
      ),
    );
  }
}
