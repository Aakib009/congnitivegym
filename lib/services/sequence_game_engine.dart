import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/sequence_engine_models.dart';

/// Independent, UI-free state machine & gameplay engine for Sequence Master.
///
/// Manages deterministic/seeded random sequence generation, playback timing,
/// per-step input validation across forward & reverse recall rules, round
/// progression, difficulty scaling, scoring, accuracy, pause/resume/restart,
/// and final session summary telemetry.
class SequenceGameEngine extends ChangeNotifier {
  final Random _random;
  final DateTime Function() _now;
  final Duration prepareDuration;
  final Duration feedbackDuration;

  SequenceGameMode _mode;
  SequenceGameDifficulty _difficulty;
  SequenceEnginePhase _phase = SequenceEnginePhase.idle;
  SequenceEnginePhase? _phaseBeforePause;

  int _roundNumber = 0;
  int _currentSequenceLength = 0;
  int _playbackStep = -1;
  int? _activeDisplayTileId;
  int? _lastTappedTileId;
  bool? _lastTapWasCorrect;
  bool _isGapBeat = false;

  List<int> _shownSequence = const [];
  List<int> _expectedSequence = const [];
  final List<int> _enteredSequence = <int>[];
  final List<SequenceRoundRecord> _roundRecords = <SequenceRoundRecord>[];

  int _correctRounds = 0;
  int _incorrectRounds = 0;
  int _highestSequenceCompleted = 0;
  int _totalInputsCorrect = 0;
  int _totalInputsWrong = 0;
  int _totalScore = 0;
  int _streak = 0;
  int _bestStreak = 0;
  int _remainingInputSeconds = 0;

  String _sessionId = '';
  DateTime? _sessionStartedAt;
  DateTime? _inputWindowStartedAt;
  int _accumulatedPausedMs = 0;
  DateTime? _pausedStartedAt;
  int _roundElapsedMsBeforePause = 0;
  bool _isDisposed = false;

  Timer? _phaseTimer;
  Timer? _countdownTimer;

  SequenceGameEngine({
    SequenceGameMode initialMode = SequenceGameMode.colorSequence,
    SequenceGameDifficulty initialDifficulty = SequenceGameDifficulty.medium,
    int? seed,
    DateTime Function()? clock,
    this.prepareDuration = const Duration(milliseconds: 500),
    this.feedbackDuration = const Duration(milliseconds: 700),
  }) : _mode = initialMode,
       _difficulty = initialDifficulty,
       _random = Random(seed),
       _now = clock ?? DateTime.now {
    _currentSequenceLength = _difficulty.startLength;
  }

  // ---------------------------------------------------------------------------
  // Read-only state selectors
  // ---------------------------------------------------------------------------
  SequenceGameMode get mode => _mode;
  SequenceGameDifficulty get difficulty => _difficulty;
  SequenceEnginePhase get phase => _phase;
  List<SequenceTileSpec> get tiles => SequenceTileCatalog.tilesForMode(_mode);

  int get roundNumber => _roundNumber;
  int get totalRounds => _difficulty.totalRounds;
  int get currentSequenceLength => _currentSequenceLength;
  int get playbackStep => _playbackStep;
  int? get activeDisplayTileId => _activeDisplayTileId;
  int? get lastTappedTileId => _lastTappedTileId;
  bool? get lastTapWasCorrect => _lastTapWasCorrect;

  List<int> get shownSequence => List.unmodifiable(_shownSequence);
  List<int> get expectedSequence => List.unmodifiable(_expectedSequence);
  List<int> get enteredSequence => List.unmodifiable(_enteredSequence);
  List<SequenceRoundRecord> get roundRecords =>
      List.unmodifiable(_roundRecords);

  int get correctRounds => _correctRounds;
  int get incorrectRounds => _incorrectRounds;
  int get highestSequenceCompleted => _highestSequenceCompleted;
  int get totalInputsCorrect => _totalInputsCorrect;
  int get totalInputsWrong => _totalInputsWrong;
  int get totalScore => _totalScore;
  int get streak => _streak;
  int get bestStreak => _bestStreak;
  int get remainingInputSeconds => _remainingInputSeconds;
  int get totalInputSecondsForRound =>
      _difficulty.effectiveInputSeconds(mode: _mode);
  String get sessionId => _sessionId;

  bool get isPlayingActive =>
      _phase == SequenceEnginePhase.preparing ||
      _phase == SequenceEnginePhase.showing ||
      _phase == SequenceEnginePhase.awaitingInput ||
      _phase == SequenceEnginePhase.roundSuccess ||
      _phase == SequenceEnginePhase.roundFailed;

  bool get canAcceptInput => _phase == SequenceEnginePhase.awaitingInput;
  bool get isPaused => _phase == SequenceEnginePhase.paused;
  bool get isCompleted => _phase == SequenceEnginePhase.completed;

  double get accuracyPercentage {
    final completed = _roundRecords.length;
    if (completed == 0) return 0.0;
    return (_correctRounds / completed) * 100.0;
  }

  int get averageResponseTimeMs {
    if (_roundRecords.isEmpty) return 0;
    final totalMs = _roundRecords.fold<int>(
      0,
      (sum, r) => sum + r.responseTimeMs,
    );
    return (totalMs / _roundRecords.length).round();
  }

  int get elapsedSessionSeconds {
    final started = _sessionStartedAt;
    if (started == null) return 0;
    final currentPauseMs = _pausedStartedAt == null
        ? 0
        : _now().difference(_pausedStartedAt!).inMilliseconds;
    final ms =
        _now().difference(started).inMilliseconds -
        _accumulatedPausedMs -
        currentPauseMs;
    return max(0, (ms / 1000).round());
  }

  /// Normalized performance score (0-100) aligned with Cognitive Gym metrics.
  double get performanceScore {
    final raw = (accuracyPercentage * 0.80) + _difficulty.difficultyScoreBonus;
    return raw.clamp(0.0, 100.0).toDouble();
  }

  // ---------------------------------------------------------------------------
  // Configuration & Random Sequence Generation
  // ---------------------------------------------------------------------------
  void setMode(SequenceGameMode mode) {
    if (isPlayingActive || _phase == SequenceEnginePhase.paused) return;
    if (_mode == mode) return;
    _mode = mode;
    _notify();
  }

  void setDifficulty(SequenceGameDifficulty difficulty) {
    if (isPlayingActive || _phase == SequenceEnginePhase.paused) return;
    if (_difficulty == difficulty) return;
    _difficulty = difficulty;
    _currentSequenceLength = difficulty.startLength;
    _notify();
  }

  /// Generates a randomized sequence of tile IDs for [length] within [tileCount].
  /// Prevents three identical consecutive tiles when [tileCount] >= 2 so patterns
  /// remain cognitively engaging and readable during playback.
  List<int> generateSequence({required int length, required int tileCount}) {
    if (length <= 0) {
      throw ArgumentError.value(length, 'length', 'must be positive');
    }
    if (tileCount <= 0) {
      throw ArgumentError.value(tileCount, 'tileCount', 'must be positive');
    }

    final seq = <int>[];
    for (var i = 0; i < length; i++) {
      var candidate = _random.nextInt(tileCount);
      if (tileCount >= 2 &&
          i >= 2 &&
          seq[i - 1] == candidate &&
          seq[i - 2] == candidate) {
        candidate =
            (candidate + 1 + _random.nextInt(tileCount - 1)) % tileCount;
      }
      seq.add(candidate);
    }
    return List.unmodifiable(seq);
  }

  /// Computes expected input sequence for a given mode rule.
  List<int> expectedOrderFor(List<int> shown, SequenceGameMode mode) {
    if (mode.isReverseOrder) {
      return List.unmodifiable(shown.reversed);
    }
    return List.unmodifiable(shown);
  }

  // ---------------------------------------------------------------------------
  // Session Lifecycle: Start / Restart / Pause / Resume / Abort
  // ---------------------------------------------------------------------------
  void startSession({
    SequenceGameMode? mode,
    SequenceGameDifficulty? difficulty,
  }) {
    if (_isDisposed) return;
    _cancelTimers();
    if (mode != null) _mode = mode;
    if (difficulty != null) _difficulty = difficulty;

    final started = _now();
    _sessionId =
        'seq_${_mode.id}_${_difficulty.id}_${started.microsecondsSinceEpoch}';
    _sessionStartedAt = started;
    _accumulatedPausedMs = 0;
    _pausedStartedAt = null;
    _roundElapsedMsBeforePause = 0;

    _roundNumber = 0;
    _currentSequenceLength = _difficulty.startLength;
    _correctRounds = 0;
    _incorrectRounds = 0;
    _highestSequenceCompleted = 0;
    _totalInputsCorrect = 0;
    _totalInputsWrong = 0;
    _totalScore = 0;
    _streak = 0;
    _bestStreak = 0;
    _roundRecords.clear();
    _phaseBeforePause = null;
    _lastTappedTileId = null;
    _lastTapWasCorrect = null;

    _beginNextRound();
  }

  void restartSession() => startSession();

  void resetToIdle() {
    _cancelTimers();
    _phase = SequenceEnginePhase.idle;
    _phaseBeforePause = null;
    _activeDisplayTileId = null;
    _playbackStep = -1;
    _enteredSequence.clear();
    _shownSequence = const [];
    _expectedSequence = const [];
    _lastTappedTileId = null;
    _lastTapWasCorrect = null;
    _notify();
  }

  void pause() {
    if (_isDisposed || !isPlayingActive) return;
    _cancelTimers();
    _phaseBeforePause = _phase;
    _pausedStartedAt = _now();
    if (_phase == SequenceEnginePhase.awaitingInput &&
        _inputWindowStartedAt != null) {
      _roundElapsedMsBeforePause += max(
        0,
        _pausedStartedAt!.difference(_inputWindowStartedAt!).inMilliseconds,
      );
      _inputWindowStartedAt = null;
    }
    _phase = SequenceEnginePhase.paused;
    _notify();
  }

  void resume() {
    if (_isDisposed || _phase != SequenceEnginePhase.paused) return;
    final pausedAt = _pausedStartedAt;
    if (pausedAt != null) {
      _accumulatedPausedMs += max(
        0,
        _now().difference(pausedAt).inMilliseconds,
      );
      _pausedStartedAt = null;
    }

    final previous = _phaseBeforePause ?? SequenceEnginePhase.awaitingInput;
    _phaseBeforePause = null;
    _phase = previous;

    switch (previous) {
      case SequenceEnginePhase.preparing:
        _schedulePreparingCompletion();
        break;
      case SequenceEnginePhase.showing:
        _scheduleNextPlaybackBeat();
        break;
      case SequenceEnginePhase.awaitingInput:
        _inputWindowStartedAt = _now();
        _armCountdownTimer();
        break;
      case SequenceEnginePhase.roundSuccess:
      case SequenceEnginePhase.roundFailed:
        _scheduleAfterRoundFeedback();
        break;
      case SequenceEnginePhase.idle:
      case SequenceEnginePhase.paused:
      case SequenceEnginePhase.completed:
        break;
    }
    _notify();
  }

  // ---------------------------------------------------------------------------
  // Round Playback & Input Validation
  // ---------------------------------------------------------------------------
  void _beginNextRound() {
    if (_isDisposed) return;
    if (_roundNumber >= totalRounds) {
      _completeSession();
      return;
    }

    _roundNumber += 1;
    _enteredSequence.clear();
    _lastTappedTileId = null;
    _lastTapWasCorrect = null;
    _roundElapsedMsBeforePause = 0;
    _inputWindowStartedAt = null;

    _shownSequence = generateSequence(
      length: _currentSequenceLength,
      tileCount: _mode.tileCount,
    );
    _expectedSequence = expectedOrderFor(_shownSequence, _mode);
    _remainingInputSeconds = totalInputSecondsForRound;

    _playbackStep = -1;
    _activeDisplayTileId = null;
    _isGapBeat = false;
    _phase = SequenceEnginePhase.preparing;
    _notify();

    if (prepareDuration <= Duration.zero) {
      _startPlayback();
    } else {
      _schedulePreparingCompletion();
    }
  }

  void _schedulePreparingCompletion() {
    _phaseTimer?.cancel();
    _phaseTimer = Timer(prepareDuration, () {
      if (_isDisposed || _phase != SequenceEnginePhase.preparing) return;
      _startPlayback();
    });
  }

  void _startPlayback() {
    if (_isDisposed) return;
    _phase = SequenceEnginePhase.showing;
    _playbackStep = 0;
    _isGapBeat = false;
    _activeDisplayTileId = _shownSequence[0];
    _notify();
    _scheduleNextPlaybackBeat();
  }

  void _scheduleNextPlaybackBeat() {
    _phaseTimer?.cancel();
    if (_phase != SequenceEnginePhase.showing) return;

    final stepMs = _isGapBeat
        ? _difficulty.effectiveGapMs(mode: _mode)
        : _difficulty.effectiveDisplayMs(mode: _mode, currentStreak: _streak);

    _phaseTimer = Timer(Duration(milliseconds: stepMs), () {
      if (_isDisposed || _phase != SequenceEnginePhase.showing) return;

      if (!_isGapBeat) {
        // End highlight beat: turn tile off briefly before next step.
        _activeDisplayTileId = null;
        if (_playbackStep >= _shownSequence.length - 1) {
          _enterInputPhase();
          return;
        }
        _isGapBeat = true;
        _notify();
        _scheduleNextPlaybackBeat();
      } else {
        // Advance to next tile highlight.
        _playbackStep += 1;
        _isGapBeat = false;
        _activeDisplayTileId = _shownSequence[_playbackStep];
        _notify();
        _scheduleNextPlaybackBeat();
      }
    });
  }

  void _enterInputPhase() {
    if (_isDisposed) return;
    _phaseTimer?.cancel();
    _activeDisplayTileId = null;
    _playbackStep = -1;
    _phase = SequenceEnginePhase.awaitingInput;
    _inputWindowStartedAt = _now();
    _roundElapsedMsBeforePause = 0;
    _armCountdownTimer();
    _notify();
  }

  void _armCountdownTimer() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_isDisposed || _phase != SequenceEnginePhase.awaitingInput) {
        timer.cancel();
        return;
      }
      if (_remainingInputSeconds <= 1) {
        timer.cancel();
        _remainingInputSeconds = 0;
        _finalizeRound(isCorrect: false, timedOut: true);
        return;
      }
      _remainingInputSeconds -= 1;
      _notify();
    });
  }

  /// Processes a single user tile tap during [SequenceEnginePhase.awaitingInput].
  /// Returns `true` if accepted cleanly, `false` if ignored or rejected.
  bool submitTileInput(int tileId) {
    if (_isDisposed || _phase != SequenceEnginePhase.awaitingInput) {
      return false;
    }
    if (tileId < 0 || tileId >= _mode.tileCount) {
      return false;
    }
    if (_enteredSequence.length >= _expectedSequence.length) {
      return false;
    }

    final expectedTile = _expectedSequence[_enteredSequence.length];
    final stepCorrect = tileId == expectedTile;
    _enteredSequence.add(tileId);
    _lastTappedTileId = tileId;
    _lastTapWasCorrect = stepCorrect;

    if (stepCorrect) {
      _totalInputsCorrect += 1;
      if (_enteredSequence.length == _expectedSequence.length) {
        _finalizeRound(isCorrect: true, timedOut: false);
      } else {
        _notify();
      }
    } else {
      _totalInputsWrong += 1;
      _finalizeRound(isCorrect: false, timedOut: false);
    }
    return true;
  }

  void _finalizeRound({required bool isCorrect, required bool timedOut}) {
    _cancelTimers();
    final elapsedMs = _measureRoundInputMs();
    var points = 0;

    if (isCorrect) {
      _correctRounds += 1;
      _streak += 1;
      _bestStreak = max(_bestStreak, _streak);
      _highestSequenceCompleted = max(
        _highestSequenceCompleted,
        _shownSequence.length,
      );

      final base = _shownSequence.length * 25;
      final streakBonus = (_streak - 1) * 15;
      final speedRatio = totalInputSecondsForRound == 0
          ? 0.0
          : (_remainingInputSeconds / totalInputSecondsForRound).clamp(
              0.0,
              1.0,
            );
      final speedBonus = _mode.hasSpeedPressure
          ? (speedRatio * 60).round()
          : (speedRatio * 30).round();
      points = ((base + streakBonus + speedBonus) * _difficulty.scoreMultiplier)
          .round();
      _totalScore += points;

      // Adaptive scaling: grow sequence length upon success up to difficulty cap.
      _currentSequenceLength = min(
        _difficulty.maxLength,
        _currentSequenceLength + 1,
      );
      _phase = SequenceEnginePhase.roundSuccess;
    } else {
      _incorrectRounds += 1;
      _streak = 0;

      // Gentle step-down if already above difficulty floor.
      _currentSequenceLength = max(
        _difficulty.startLength,
        _currentSequenceLength - 1,
      );
      _phase = SequenceEnginePhase.roundFailed;
    }

    _roundRecords.add(
      SequenceRoundRecord(
        roundNumber: _roundNumber,
        sequenceLength: _shownSequence.length,
        shownSequence: List.unmodifiable(_shownSequence),
        expectedSequence: List.unmodifiable(_expectedSequence),
        enteredSequence: List.unmodifiable(_enteredSequence),
        isCorrect: isCorrect,
        timedOut: timedOut,
        responseTimeMs: elapsedMs,
        pointsEarned: points,
      ),
    );

    _notify();
    if (feedbackDuration <= Duration.zero) {
      _advanceAfterFeedback();
    } else {
      _scheduleAfterRoundFeedback();
    }
  }

  void _scheduleAfterRoundFeedback() {
    _phaseTimer?.cancel();
    _phaseTimer = Timer(feedbackDuration, () {
      if (_isDisposed) return;
      if (_phase != SequenceEnginePhase.roundSuccess &&
          _phase != SequenceEnginePhase.roundFailed) {
        return;
      }
      _advanceAfterFeedback();
    });
  }

  void _advanceAfterFeedback() {
    if (_roundNumber >= totalRounds) {
      _completeSession();
    } else {
      _beginNextRound();
    }
  }

  void _completeSession() {
    _cancelTimers();
    _activeDisplayTileId = null;
    _playbackStep = -1;
    _phase = SequenceEnginePhase.completed;
    _notify();
  }

  /// Builds an immutable [SequenceSessionResult] representing the session outcome.
  SequenceSessionResult buildSessionResult() {
    return SequenceSessionResult(
      sessionId: _sessionId,
      mode: _mode,
      difficulty: _difficulty,
      totalRounds: _roundRecords.length,
      correctAnswers: _correctRounds,
      incorrectAnswers: _incorrectRounds,
      highestSequenceCompleted: _highestSequenceCompleted,
      totalInputsCorrect: _totalInputsCorrect,
      totalInputsWrong: _totalInputsWrong,
      accuracyPercentage: accuracyPercentage,
      averageResponseTimeMs: averageResponseTimeMs,
      totalScore: _totalScore,
      performanceScore: performanceScore,
      sessionDurationSeconds: elapsedSessionSeconds,
      bestStreak: _bestStreak,
      rounds: List.unmodifiable(_roundRecords),
      completedAt: _now(),
    );
  }

  int _measureRoundInputMs() {
    final activeMs = _inputWindowStartedAt == null
        ? 0
        : max(0, _now().difference(_inputWindowStartedAt!).inMilliseconds);
    return max(1, _roundElapsedMsBeforePause + activeMs);
  }

  void _cancelTimers() {
    _phaseTimer?.cancel();
    _phaseTimer = null;
    _countdownTimer?.cancel();
    _countdownTimer = null;
  }

  void _notify() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _cancelTimers();
    super.dispose();
  }
}
