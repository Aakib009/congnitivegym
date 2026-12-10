import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/daily_workout.dart';
import '../models/sequence_engine_models.dart';
import '../models/sequence_master.dart';
import '../routes/app_router.dart';
import '../services/achievement_service.dart';
import '../services/exercise_scoring_service.dart';
import '../services/personal_best_service.dart';
import '../services/progress_service.dart';
import '../services/sequence_game_engine.dart';
import '../services/sequence_stats_service.dart';
import '../services/sound_service.dart';
import '../utils/app_colors.dart';
import '../widgets/game_hud.dart';
import '../widgets/gym_card.dart';
import '../widgets/sequence_master/sequence_tile_board.dart';
import '../widgets/sequence_master/sequence_views.dart';
import '../widgets/tactile_fx.dart';

enum SequenceMasterView {
  dashboard,
  modeSelect,
  difficultySelect,
  playing,
  results,
  statistics,
}

/// Complete, standalone Sequence Master brain-training game within Cognitive Gym.
///
/// Supports five distinct training modes (Color Sequence, Number Recall,
/// Shape Sequence, Reverse Recall, Speed Challenge) across four difficulty
/// tiers (Easy, Medium, Hard, Expert) powered by an independent UI-free
/// [SequenceGameEngine].
class SequenceMasterScreen extends StatefulWidget {
  final SequenceGameMode? initialMode;
  final SequenceGameDifficulty? initialGameDifficulty;
  final SequenceMasterDifficulty? initialDifficulty;
  final SequenceMasterView initialView;
  final int? randomSeed;
  final Duration? prepareDurationOverride;
  final Duration? feedbackDurationOverride;

  const SequenceMasterScreen({
    super.key,
    this.initialMode,
    this.initialGameDifficulty,
    this.initialDifficulty,
    this.initialView = SequenceMasterView.dashboard,
    this.randomSeed,
    this.prepareDurationOverride,
    this.feedbackDurationOverride,
  });

  @override
  State<SequenceMasterScreen> createState() => _SequenceMasterScreenState();
}

class _SequenceMasterScreenState extends State<SequenceMasterScreen>
    with WidgetsBindingObserver {
  late final SequenceGameEngine _engine;
  late SequenceMasterView _view;
  StreamSubscription<AchievementItem>? _achievementSubscription;

  final FloatingBurstController _burstController = FloatingBurstController();
  int _shakeCounter = 0;
  int _lastProcessedRounds = 0;
  int _lastTimedSecond = -1;
  bool _isSubmittingResults = false;
  bool _pauseDialogVisible = false;
  String? _submittedSessionId;

  SequenceSessionResult? _lastSummary;
  int _lastXpEarned = 0;
  int _lastLogicGain = 0;
  PersonalBestDiff? _lastPbDiff;
  bool _lastModePb = false;

  SequenceGameDifficulty _resolveInitialDifficulty() {
    if (widget.initialGameDifficulty != null) {
      return widget.initialGameDifficulty!;
    }
    switch (widget.initialDifficulty) {
      case SequenceMasterDifficulty.easy:
        return SequenceGameDifficulty.easy;
      case SequenceMasterDifficulty.medium:
        return SequenceGameDifficulty.medium;
      case SequenceMasterDifficulty.hard:
        return SequenceGameDifficulty.hard;
      case null:
        return SequenceGameDifficulty.medium;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _view = widget.initialView;
    _engine = SequenceGameEngine(
      initialMode: widget.initialMode ?? SequenceGameMode.colorSequence,
      initialDifficulty: _resolveInitialDifficulty(),
      seed: widget.randomSeed,
      prepareDuration:
          widget.prepareDurationOverride ?? const Duration(milliseconds: 500),
      feedbackDuration:
          widget.feedbackDurationOverride ?? const Duration(milliseconds: 700),
    );
    _engine.addListener(_onEngineChanged);

    SequenceStatsService.instance.init();
    _achievementSubscription = AchievementService.instance.onAchievementUnlocked
        .listen((item) {
          if (mounted) {
            AchievementService.showUnlockSnackBar(context, item);
          }
        });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      if (_view == SequenceMasterView.playing && _engine.isPlayingActive) {
        _engine.pause();
        Future.microtask(() {
          if (mounted &&
              _view == SequenceMasterView.playing &&
              _engine.isPaused &&
              !_pauseDialogVisible) {
            _showPauseModal();
          }
        });
      }
    } else if (state == AppLifecycleState.resumed) {
      if (mounted &&
          _view == SequenceMasterView.playing &&
          _engine.isPaused &&
          !_pauseDialogVisible) {
        _showPauseModal();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _achievementSubscription?.cancel();
    _engine.removeListener(_onEngineChanged);
    _engine.dispose();
    _burstController.dispose();
    super.dispose();
  }

  void _onEngineChanged() {
    if (!mounted) return;

    // Urgent tick sound in final 5 seconds of input phase
    if (_engine.phase == SequenceEnginePhase.awaitingInput) {
      final sec = _engine.remainingInputSeconds;
      if (sec != _lastTimedSecond && sec > 0 && sec <= 5) {
        _lastTimedSecond = sec;
        SoundService.instance.playTimerTickUrgent();
      }
    } else {
      _lastTimedSecond = -1;
    }

    // Emit tactile/audio feedback once per completed round
    final records = _engine.roundRecords;
    if (records.length > _lastProcessedRounds) {
      _lastProcessedRounds = records.length;
      final latest = records.last;
      if (latest.isCorrect) {
        SoundService.instance.playComboHit(_engine.streak);
        _burstController.emit(
          _engine.streak >= 2
              ? 'x${_engine.streak} STREAK • +${latest.pointsEarned}'
              : '+${latest.pointsEarned} PTS',
          color: _engine.streak >= 3
              ? AppColors.mathYellow
              : AppColors.accentEmerald,
          icon: Icons.bolt_rounded,
        );
      } else {
        SoundService.instance.playErrorBuzz();
        HapticFeedback.heavyImpact();
        _shakeCounter += 1;
        _burstController.emit(
          latest.timedOut ? 'TIME OUT' : 'SEQUENCE MISS',
          color: AppColors.errorRed,
          icon: Icons.close_rounded,
        );
      }
    }

    // Handle session completion automatically & idempotently
    if (_engine.phase == SequenceEnginePhase.completed &&
        _submittedSessionId != _engine.sessionId &&
        !_isSubmittingResults) {
      _finalizeAndRecordSession();
    }
  }

  void _startTrainingSession() {
    SoundService.instance.playTap();
    _lastProcessedRounds = 0;
    _lastTimedSecond = -1;
    _submittedSessionId = null;
    _lastSummary = null;
    _lastXpEarned = 0;
    _lastLogicGain = 0;
    _lastPbDiff = null;
    _lastModePb = false;

    setState(() {
      _view = SequenceMasterView.playing;
    });
    _engine.startSession();
  }

  Future<void> _finalizeAndRecordSession() async {
    final sessionId = _engine.sessionId;
    if (_isSubmittingResults || _submittedSessionId == sessionId) return;

    setState(() {
      _isSubmittingResults = true;
    });

    final summary = _engine.buildSessionResult();
    try {
      final coreDifficulty = summary.difficulty.mappedCoreDifficulty;
      final xpEarned = await ProgressService.instance
          .recordSequenceMasterCompletion(
            performanceScore: summary.performanceScore,
            accuracy: summary.accuracyPercentage,
            durationSeconds: summary.sessionDurationSeconds,
            difficulty: coreDifficulty,
            correctAnswers: summary.correctAnswers,
            idempotencyKey: sessionId,
          );
      final logicGain = ExerciseScoringService.scaledGain(
        ExerciseScoringService.sequenceMasterBaseLogicPoints,
        summary.performanceScore,
      );

      final pbDiff = await PersonalBestService.instance.recordOutcome(
        exerciseType: 'sequence_master',
        score: summary.performanceScore,
        accuracy: summary.accuracyPercentage,
        combo: summary.bestStreak,
        durationSeconds: summary.sessionDurationSeconds,
        clearedSubId: summary.highestSequenceCompleted > 0
            ? '${summary.mode.id}_${summary.difficulty.id}'
            : null,
      );
      final isModePb = await SequenceStatsService.instance.recordSession(
        summary,
      );

      if (!mounted) return;
      if (isModePb || pbDiff.hasAnyRecord) {
        SoundService.instance.playPersonalBestFanfare();
      }
      setState(() {
        _submittedSessionId = sessionId;
        _lastSummary = summary;
        _lastXpEarned = xpEarned;
        _lastLogicGain = logicGain;
        _lastPbDiff = pbDiff;
        _lastModePb = isModePb;
        _view = SequenceMasterView.results;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submittedSessionId = sessionId;
        _lastSummary = summary;
        _view = SequenceMasterView.results;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Run finished. Offline stats could not sync completely.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSubmittingResults = false;
        });
      }
    }
  }

  Future<void> _handlePausePressed() async {
    if (_view != SequenceMasterView.playing) return;
    if (_engine.isPlayingActive) {
      _engine.pause();
    }
    await _showPauseModal();
  }

  Future<void> _showPauseModal() async {
    if (_pauseDialogVisible) return;
    _pauseDialogVisible = true;
    final action = await showGamePauseDialog(
      context,
      gameTitle: _engine.mode.title,
      subtitle:
          '${_engine.difficulty.label} tier • Round ${_engine.roundNumber} of '
          '${_engine.totalRounds}. Timers and sequence playback are paused.',
    );
    _pauseDialogVisible = false;
    if (!mounted) return;
    switch (action) {
      case GamePauseAction.resume:
        _engine.resume();
        break;
      case GamePauseAction.restart:
        _startTrainingSession();
        break;
      case GamePauseAction.exit:
        _returnToGames();
        break;
    }
  }

  void _navigateBack() {
    SoundService.instance.playTap();
    switch (_view) {
      case SequenceMasterView.dashboard:
        _returnToGames();
        break;
      case SequenceMasterView.modeSelect:
      case SequenceMasterView.difficultySelect:
      case SequenceMasterView.statistics:
        setState(() => _view = SequenceMasterView.dashboard);
        break;
      case SequenceMasterView.playing:
        _handlePausePressed();
        break;
      case SequenceMasterView.results:
        _engine.resetToIdle();
        setState(() => _view = SequenceMasterView.dashboard);
        break;
    }
  }

  void _returnToGames() {
    _engine.resetToIdle();
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(AppRouter.gamesRoute);
      }
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      setState(() => _view = SequenceMasterView.dashboard);
    }
  }

  String get _appBarTitle {
    switch (_view) {
      case SequenceMasterView.dashboard:
        return 'Sequence Master';
      case SequenceMasterView.modeSelect:
        return 'Select Mode';
      case SequenceMasterView.difficultySelect:
        return 'Select Difficulty';
      case SequenceMasterView.playing:
        return _engine.mode.title;
      case SequenceMasterView.results:
        return 'Session Results';
      case SequenceMasterView.statistics:
        return 'Sequence Statistics';
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _view == SequenceMasterView.dashboard,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _navigateBack();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            key: const ValueKey('sequence-back-button'),
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: _navigateBack,
          ),
          title: Text(
            _appBarTitle,
            style: GoogleFonts.rajdhani(fontWeight: FontWeight.w700),
          ),
          centerTitle: true,
          actions: [
            if (_view == SequenceMasterView.playing)
              IconButton(
                key: const ValueKey('sequence-pause-button'),
                icon: const Icon(Icons.pause_circle_outline_rounded),
                tooltip: 'Pause session',
                onPressed: _handlePausePressed,
              )
            else if (_view != SequenceMasterView.statistics)
              IconButton(
                key: const ValueKey('sequence-appbar-stats-button'),
                icon: const Icon(Icons.bar_chart_rounded),
                tooltip: 'View Statistics',
                onPressed: () {
                  SoundService.instance.playTap();
                  setState(() => _view = SequenceMasterView.statistics);
                },
              ),
          ],
        ),
        body: ListenableBuilder(
          listenable: Listenable.merge([
            _engine,
            SequenceStatsService.instance,
          ]),
          builder: (context, _) {
            final stats = SequenceStatsService.instance.stats;
            switch (_view) {
              case SequenceMasterView.dashboard:
                return SequenceDashboardView(
                  selectedMode: _engine.mode,
                  selectedDifficulty: _engine.difficulty,
                  stats: stats,
                  onStartTraining: _startTrainingSession,
                  onOpenModes: () {
                    SoundService.instance.playTap();
                    setState(() => _view = SequenceMasterView.modeSelect);
                  },
                  onOpenDifficulties: () {
                    SoundService.instance.playTap();
                    setState(() => _view = SequenceMasterView.difficultySelect);
                  },
                  onOpenStats: () {
                    SoundService.instance.playTap();
                    setState(() => _view = SequenceMasterView.statistics);
                  },
                );

              case SequenceMasterView.modeSelect:
                return SequenceModeSelectView(
                  selectedMode: _engine.mode,
                  stats: stats,
                  onSelectMode: (mode) {
                    SoundService.instance.playTap();
                    _engine.setMode(mode);
                  },
                  onContinueToDifficulty: () {
                    SoundService.instance.playTap();
                    setState(() => _view = SequenceMasterView.difficultySelect);
                  },
                );

              case SequenceMasterView.difficultySelect:
                return SequenceDifficultySelectView(
                  selectedMode: _engine.mode,
                  selectedDifficulty: _engine.difficulty,
                  onSelectDifficulty: (diff) {
                    SoundService.instance.playTap();
                    _engine.setDifficulty(diff);
                  },
                  onStartSession: _startTrainingSession,
                );

              case SequenceMasterView.playing:
                return _buildGameplayBody(context);

              case SequenceMasterView.results:
                final summary = _lastSummary ?? _engine.buildSessionResult();
                return SequenceResultsView(
                  summary: summary,
                  xpEarned: _lastXpEarned,
                  logicPointsEarned: _lastLogicGain,
                  pbDiff: _lastPbDiff,
                  isModePersonalBest: _lastModePb,
                  onPlayAgain: _startTrainingSession,
                  onChangeMode: () {
                    SoundService.instance.playTap();
                    _engine.resetToIdle();
                    setState(() => _view = SequenceMasterView.modeSelect);
                  },
                  onViewStats: () {
                    SoundService.instance.playTap();
                    _engine.resetToIdle();
                    setState(() => _view = SequenceMasterView.statistics);
                  },
                  onReturnToGames: _returnToGames,
                );

              case SequenceMasterView.statistics:
                return SequenceStatsView(
                  stats: stats,
                  onStartTraining: _startTrainingSession,
                );
            }
          },
        ),
      ),
    );
  }

  Widget _buildGameplayBody(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = _engine.mode.accentColor(isDark: isDark);
    final muted = isDark
        ? AppColors.textSecondaryDark
        : AppColors.textSecondaryLight;
    final remaining = _engine.remainingInputSeconds;
    final timerUrgent =
        _engine.phase == SequenceEnginePhase.awaitingInput && remaining <= 5;
    final roundProgress = _engine.totalRounds == 0
        ? 0.0
        : _engine.roundNumber / _engine.totalRounds;

    return FloatingBurstHost(
      controller: _burstController,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Compact Gameplay HUD Header
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Round ${_engine.roundNumber} of ${_engine.totalRounds} '
                          '• Len ${_engine.currentSequenceLength}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            Text(
                              _engine.difficulty.label,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: _engine.difficulty.badgeColor(
                                  isDark: isDark,
                                ),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'Score ${_engine.totalScore}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: AppColors.accentAmber,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (_engine.streak > 0)
                              Text(
                                'x${_engine.streak} streak',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: AppColors.accentEmerald,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  _GameplayTimerBadge(
                    key: const ValueKey('sequence-timer'),
                    seconds: remaining,
                    isUrgent: timerUrgent,
                    isActive:
                        _engine.phase == SequenceEnginePhase.awaitingInput,
                    accent: accent,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: roundProgress.clamp(0.0, 1.0),
                  minHeight: 5,
                  backgroundColor: isDark
                      ? AppColors.borderDark
                      : AppColors.borderLightClean,
                  valueColor: AlwaysStoppedAnimation<Color>(accent),
                ),
              ),
              const SizedBox(height: 12),

              // Instruction / Phase Status Card + Input Slot Indicators
              ShakeErrorBox(
                shakeTrigger: _shakeCounter,
                child: GymCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  borderColor: _phaseBorderColor(accent),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            _phaseIcon(),
                            color: _phaseBorderColor(accent),
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _phaseHeadline(),
                              key: const ValueKey('sequence-phase-headline'),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          if (_engine.mode.isReverseOrder)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: accent.withAlpha(28),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: accent.withAlpha(110),
                                ),
                              ),
                              child: Text(
                                'REVERSE',
                                style: GoogleFonts.spaceGrotesk(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: accent,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _SequenceStepDots(
                        totalSteps: _engine.shownSequence.length,
                        playbackStep:
                            _engine.phase == SequenceEnginePhase.showing
                            ? _engine.playbackStep
                            : -1,
                        enteredCount: _engine.enteredSequence.length,
                        isShowing: _engine.phase == SequenceEnginePhase.showing,
                        isFailed:
                            _engine.phase == SequenceEnginePhase.roundFailed,
                        accent: accent,
                        muted: muted,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Interactive Game Tile Board (Fills remaining height safely)
              Expanded(
                child: SequenceTileBoard(
                  mode: _engine.mode,
                  tiles: _engine.tiles,
                  highlightedTileId: _engine.activeDisplayTileId,
                  lastTappedTileId: _engine.lastTappedTileId,
                  lastTapWasCorrect: _engine.lastTapWasCorrect,
                  canAcceptInput: _engine.canAcceptInput,
                  onTileTap: (tileId) {
                    SoundService.instance.playSoftTap();
                    _engine.submitTileInput(tileId);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _phaseBorderColor(Color modeAccent) {
    switch (_engine.phase) {
      case SequenceEnginePhase.roundSuccess:
        return AppColors.accentEmerald;
      case SequenceEnginePhase.roundFailed:
        return AppColors.errorRed;
      case SequenceEnginePhase.awaitingInput:
        return modeAccent;
      default:
        return modeAccent.withAlpha(110);
    }
  }

  IconData _phaseIcon() {
    switch (_engine.phase) {
      case SequenceEnginePhase.preparing:
        return Icons.visibility_rounded;
      case SequenceEnginePhase.showing:
        return Icons.play_circle_fill_rounded;
      case SequenceEnginePhase.awaitingInput:
        return _engine.mode.isReverseOrder
            ? Icons.swap_horiz_rounded
            : Icons.touch_app_rounded;
      case SequenceEnginePhase.roundSuccess:
        return Icons.check_circle_rounded;
      case SequenceEnginePhase.roundFailed:
        return Icons.error_outline_rounded;
      case SequenceEnginePhase.paused:
        return Icons.pause_circle_rounded;
      case SequenceEnginePhase.idle:
      case SequenceEnginePhase.completed:
        return _engine.mode.icon;
    }
  }

  String _phaseHeadline() {
    switch (_engine.phase) {
      case SequenceEnginePhase.preparing:
        return 'Focus — Prepare to observe';
      case SequenceEnginePhase.showing:
        return 'Watch the sequence (${_engine.playbackStep + 1} / ${_engine.shownSequence.length})';
      case SequenceEnginePhase.awaitingInput:
        if (_engine.mode.isReverseOrder) {
          return 'Tap BACKWARDS from last to first';
        }
        return 'Repeat exact sequence (${_engine.enteredSequence.length}/${_engine.expectedSequence.length})';
      case SequenceEnginePhase.roundSuccess:
        return 'Exact sequence matched!';
      case SequenceEnginePhase.roundFailed:
        final last = _engine.roundRecords.isNotEmpty
            ? _engine.roundRecords.last
            : null;
        return (last?.timedOut ?? false)
            ? "Time's up! Advancing..."
            : 'Incorrect step — resetting streak';
      case SequenceEnginePhase.paused:
        return 'Session Paused';
      case SequenceEnginePhase.idle:
      case SequenceEnginePhase.completed:
        return _engine.mode.title;
    }
  }
}

class _GameplayTimerBadge extends StatelessWidget {
  final int seconds;
  final bool isUrgent;
  final bool isActive;
  final Color accent;

  const _GameplayTimerBadge({
    super.key,
    required this.seconds,
    required this.isUrgent,
    required this.isActive,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = isUrgent
        ? AppColors.errorRed
        : (isActive
              ? accent
              : (isDark ? AppColors.textMuted : AppColors.textMutedLight));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withAlpha(isUrgent ? 30 : 18),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withAlpha(110)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.timer_outlined, size: 16, color: color),
          const SizedBox(width: 4),
          Text(
            '${seconds}s',
            style: GoogleFonts.rajdhani(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _SequenceStepDots extends StatelessWidget {
  final int totalSteps;
  final int playbackStep;
  final int enteredCount;
  final bool isShowing;
  final bool isFailed;
  final Color accent;
  final Color muted;

  const _SequenceStepDots({
    required this.totalSteps,
    required this.playbackStep,
    required this.enteredCount,
    required this.isShowing,
    required this.isFailed,
    required this.accent,
    required this.muted,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (var i = 0; i < totalSteps; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: 18,
            height: 7,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              color: isShowing
                  ? (i == playbackStep
                        ? accent
                        : (i < playbackStep
                              ? accent.withAlpha(110)
                              : muted.withAlpha(55)))
                  : (i < enteredCount
                        ? (isFailed && i == enteredCount - 1
                              ? AppColors.errorRed
                              : AppColors.accentEmerald)
                        : muted.withAlpha(55)),
            ),
          ),
      ],
    );
  }
}
