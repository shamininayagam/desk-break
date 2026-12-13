import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import '../task_journey_state.dart';

/// State representation emitted by [JumpingJacksCounter] for UI consumption.
class JumpingJacksCounterState {
  /// The current state journey lifecycle (ready, counting, shallow, outOfFrame, success).
  final TaskJourneyState journey;

  /// The number of completed valid jumping jack repetitions.
  final int reps;

  /// Target repetitions required to complete the wake-up task.
  final int targetReps;

  /// Human-readable coach feedback displayed in the UI banner.
  final String coachMessage;

  /// Whether both arms are elevated above head level.
  final bool isArmsOverhead;

  /// Whether feet are jumped wide apart (ankle distance >= 1.7 * hip distance).
  final bool isFeetWide;

  /// Real-time ratio of ankle distance relative to hip width.
  final double feetSpreadRatio;

  /// Progress fraction towards target (0.0 to 1.0).
  final double progress;

  const JumpingJacksCounterState({
    required this.journey,
    required this.reps,
    required this.targetReps,
    required this.coachMessage,
    this.isArmsOverhead = false,
    this.isFeetWide = false,
    this.feetSpreadRatio = 1.0,
    required this.progress,
  });

  factory JumpingJacksCounterState.initial(int targetReps) => JumpingJacksCounterState(
        journey: TaskJourneyState.ready,
        reps: 0,
        targetReps: targetReps,
        coachMessage: 'Stand back so full body is visible, feet together and arms at sides',
        isArmsOverhead: false,
        isFeetWide: false,
        feetSpreadRatio: 1.0,
        progress: 0.0,
      );

  JumpingJacksCounterState copyWith({
    TaskJourneyState? journey,
    int? reps,
    int? targetReps,
    String? coachMessage,
    bool? isArmsOverhead,
    bool? isFeetWide,
    double? feetSpreadRatio,
    double? progress,
  }) {
    return JumpingJacksCounterState(
      journey: journey ?? this.journey,
      reps: reps ?? this.reps,
      targetReps: targetReps ?? this.targetReps,
      coachMessage: coachMessage ?? this.coachMessage,
      isArmsOverhead: isArmsOverhead ?? this.isArmsOverhead,
      isFeetWide: isFeetWide ?? this.isFeetWide,
      feetSpreadRatio: feetSpreadRatio ?? this.feetSpreadRatio,
      progress: progress ?? this.progress,
    );
  }
}

/// Internal stage of a single jumping jack rep cycle.
enum _JumpingJackStage {
  /// User is in starting closed stance: feet together, hands lowered near or below shoulders.
  closed,

  /// User is opening arms and jumping feet apart.
  opening,

  /// User reached full apex: hands overhead and feet spread wide simultaneously.
  openReached,
}

/// Robust kinematic rep-counter and state machine for Jumping Jacks.
///
/// Implements full-body hysteresis and anti-cheating honesty rules:
/// 1. **Coordinated Motion Rule**:
///    - Raising arms without jumping feet wide does NOT count.
///    - Jumping feet wide without raising arms overhead does NOT count.
///    - Both arms AND feet must reach full open extension in `openReached`.
/// 2. **Hysteresis Rep Progression**:
///    - `closed` -> `openReached` -> `closed` = 1 authentic repetition.
/// 3. **Shallow Rep Rejection**:
///    - Returning to closed without reaching full open apex emits `TaskJourneyState.shallow`.
/// 4. **Phone Shake Cancellation**:
///    - Normalized to the user's own body dimensions (ankle distance / hip width, wrist Y vs shoulder Y).
class JumpingJacksCounter {
  /// Target number of repetitions to satisfy the alarm task.
  final int targetReps;

  /// Default target reps if unspecified.
  static const int defaultTargetReps = 5;

  /// Minimum confidence likelihood to accept a landmark.
  static const double minLandmarkConfidence = 0.5;

  /// Feet separation ratio for a closed stance (ankles close together).
  static const double feetClosedRatio = 1.35;

  /// Feet separation ratio for an open jumping stance (ankles wide).
  static const double feetOpenRatio = 1.70;

  /// Debounce threshold in milliseconds between phase transitions to reject jitter.
  static const int minTransitionDebounceMs = 200;

  /// Minimum vertical hip elevation relative to torso length required to qualify as an authentic airborne jump (8.0%).
  static const double minJumpElevationRatio = 0.08;

  /// Minimum horizontal foot spread from body center line relative to hip width (0.65x each).
  static const double minIndividualFootSpreadRatio = 0.65;

  /// Maximum age in milliseconds for an airborne jump impulse to be considered valid for opening/landing.
  static const int jumpImpulseValidityWindowMs = 800;

  final ValueNotifier<JumpingJacksCounterState> stateNotifier;

  _JumpingJackStage _stage = _JumpingJackStage.closed;
  int _reps = 0;
  DateTime _lastTransitionTime = DateTime.now();

  // Biomechanical vertical impulse tracking
  double? _standingBaselineHipY;
  DateTime? _lastJumpImpulseTime;
  double _peakUpwardDisplacement = 0.0;

  JumpingJacksCounter({int? targetReps})
      : targetReps = targetReps ?? defaultTargetReps,
        stateNotifier = ValueNotifier<JumpingJacksCounterState>(
          JumpingJacksCounterState.initial(targetReps ?? defaultTargetReps),
        );

  int get reps => _reps;
  bool get isCompleted => _reps >= targetReps;

  /// Resets the state machine.
  void reset() {
    _stage = _JumpingJackStage.closed;
    _reps = 0;
    _lastTransitionTime = DateTime.now();
    _standingBaselineHipY = null;
    _lastJumpImpulseTime = null;
    _peakUpwardDisplacement = 0.0;
    stateNotifier.value = JumpingJacksCounterState.initial(targetReps);
  }

  /// Processes a single pose frame and evaluates jumping jack kinematics.
  void processPose(Pose? pose) {
    if (isCompleted) {
      return;
    }

    if (pose == null) {
      _emitOutOfFrame('Step back into camera view');
      return;
    }

    final leftShoulder = pose.landmarks[PoseLandmarkType.leftShoulder];
    final rightShoulder = pose.landmarks[PoseLandmarkType.rightShoulder];
    final leftHip = pose.landmarks[PoseLandmarkType.leftHip];
    final rightHip = pose.landmarks[PoseLandmarkType.rightHip];
    final leftWrist = pose.landmarks[PoseLandmarkType.leftWrist];
    final rightWrist = pose.landmarks[PoseLandmarkType.rightWrist];
    final leftAnkle = pose.landmarks[PoseLandmarkType.leftAnkle];
    final rightAnkle = pose.landmarks[PoseLandmarkType.rightAnkle];
    final nose = pose.landmarks[PoseLandmarkType.nose];

    // Check landmark availability & confidence
    final hasUpperBody = leftShoulder != null &&
        rightShoulder != null &&
        leftShoulder.likelihood >= minLandmarkConfidence &&
        rightShoulder.likelihood >= minLandmarkConfidence;

    final hasHips = leftHip != null &&
        rightHip != null &&
        leftHip.likelihood >= minLandmarkConfidence &&
        rightHip.likelihood >= minLandmarkConfidence;

    final hasWrists = leftWrist != null &&
        rightWrist != null &&
        leftWrist.likelihood >= minLandmarkConfidence &&
        rightWrist.likelihood >= minLandmarkConfidence;

    final hasAnkles = leftAnkle != null &&
        rightAnkle != null &&
        leftAnkle.likelihood >= minLandmarkConfidence &&
        rightAnkle.likelihood >= minLandmarkConfidence;

    if (!hasUpperBody || !hasHips || !hasWrists || !hasAnkles) {
      _emitOutOfFrame('Step back so full body from head to feet is visible');
      return;
    }

    // 1. Calculate Body Dimensions
    final hipWidth = math.sqrt(
      math.pow(rightHip.x - leftHip.x, 2) + math.pow(rightHip.y - leftHip.y, 2),
    );

    // Safeguard against division by zero if landmarks collapse
    final safeHipWidth = math.max(hipWidth, 20.0);

    final ankleDistance = math.sqrt(
      math.pow(rightAnkle.x - leftAnkle.x, 2) + math.pow(rightAnkle.y - leftAnkle.y, 2),
    );

    final feetRatio = ankleDistance / safeHipWidth;

    // Bilateral Foot Symmetry: Each foot must spread outward from the body midline
    final bodyCenterX = (leftHip.x + rightHip.x) / 2.0;
    final leftFootSpread = (bodyCenterX - leftAnkle.x).abs() / safeHipWidth;
    final rightFootSpread = (rightAnkle.x - bodyCenterX).abs() / safeHipWidth;
    final isBothFeetSpread = leftFootSpread >= minIndividualFootSpreadRatio &&
        rightFootSpread >= minIndividualFootSpreadRatio;

    final shoulderY = (leftShoulder.y + rightShoulder.y) / 2.0;
    final hipY = (leftHip.y + rightHip.y) / 2.0;
    final torsoHeight = math.max((hipY - shoulderY).abs(), 40.0);

    final headY = nose != null && nose.likelihood >= minLandmarkConfidence
        ? nose.y
        : shoulderY - (safeHipWidth * 0.7);

    // 2. Evaluate Arm & Leg Kinematics
    // In camera coordinates, smaller Y means higher on screen
    final isArmsOverhead = leftWrist.y < headY && rightWrist.y < headY;
    final isArmsLowered = leftWrist.y > shoulderY && rightWrist.y > shoulderY;

    final isFeetWide = feetRatio >= feetOpenRatio;
    final isFeetTogether = feetRatio <= feetClosedRatio;

    final now = DateTime.now();

    // 3. Biomechanical Jump Flight Phase Tracking:
    // When feet are together, calibrate/adapt the standing baseline hip height
    if (isFeetTogether && isArmsLowered) {
      if (_standingBaselineHipY == null) {
        _standingBaselineHipY = hipY;
      } else {
        // Smooth exponential moving average update (5% rate) when standing quietly
        _standingBaselineHipY = (_standingBaselineHipY! * 0.95) + (hipY * 0.05);
      }
      _peakUpwardDisplacement = 0.0;
    }

    // Detect upward vertical displacement (in camera coords, jump means hipY < baseline)
    if (_standingBaselineHipY != null) {
      final upwardShift = _standingBaselineHipY! - hipY;
      final upwardRatio = upwardShift / torsoHeight;

      if (upwardRatio > _peakUpwardDisplacement) {
        _peakUpwardDisplacement = upwardRatio;
      }

      // Check if vertical elevation satisfies jump impulse requirement
      if (upwardRatio >= minJumpElevationRatio) {
        _lastJumpImpulseTime = now;
      }
    }

    // A jump impulse is valid if it happened recently (within 800ms window)
    final hasRecentJumpImpulse = _lastJumpImpulseTime != null &&
        now.difference(_lastJumpImpulseTime!).inMilliseconds <= jumpImpulseValidityWindowMs;

    final elapsedMs = now.difference(_lastTransitionTime).inMilliseconds;

    // 4. State Machine Transitions with Anti-Cheat Verification
    switch (_stage) {
      case _JumpingJackStage.closed:
        if (isArmsOverhead && isFeetWide) {
          // Verify both legs spread outward (not keeping one leg stiff)
          if (!isBothFeetSpread) {
            _emitState(
              journey: TaskJourneyState.shallow,
              coachMessage: 'Jump both legs out evenly, don\'t just step one leg!',
              isArmsOverhead: isArmsOverhead,
              isFeetWide: isFeetWide,
              feetSpreadRatio: feetRatio,
            );
            return;
          }

          // Direct transition to openReached only if authentic jump impulse occurred
          if (hasRecentJumpImpulse) {
            if (elapsedMs >= minTransitionDebounceMs) {
              _stage = _JumpingJackStage.openReached;
              _lastTransitionTime = now;
              debugPrint('⭐ [JumpingJacks] Reached OPEN position with authentic jump (peakElevation=${(_peakUpwardDisplacement * 100).toStringAsFixed(1)}%)');
            }
          } else {
            // Anti-cheat trigger: feet spread and arms raised without leaving the floor
            _emitState(
              journey: TaskJourneyState.shallow,
              coachMessage: 'Jump off the floor! Don\'t just slide feet.',
              isArmsOverhead: isArmsOverhead,
              isFeetWide: isFeetWide,
              feetSpreadRatio: feetRatio,
            );
            return;
          }
        } else if ((leftWrist.y < shoulderY || rightWrist.y < shoulderY) || feetRatio > feetClosedRatio) {
          _stage = _JumpingJackStage.opening;
        }

        _emitState(
          journey: TaskJourneyState.counting,
          coachMessage: 'Jump feet wide and clap hands overhead!',
          isArmsOverhead: isArmsOverhead,
          isFeetWide: isFeetWide,
          feetSpreadRatio: feetRatio,
        );
        break;

      case _JumpingJackStage.opening:
        if (isArmsOverhead && isFeetWide) {
          // Verify both legs spread outward
          if (!isBothFeetSpread) {
            _emitState(
              journey: TaskJourneyState.shallow,
              coachMessage: 'Jump both legs out evenly, don\'t just step one leg!',
              isArmsOverhead: isArmsOverhead,
              isFeetWide: isFeetWide,
              feetSpreadRatio: feetRatio,
            );
            return;
          }

          if (hasRecentJumpImpulse) {
            if (elapsedMs >= minTransitionDebounceMs) {
              _stage = _JumpingJackStage.openReached;
              _lastTransitionTime = now;
              debugPrint('⭐ [JumpingJacks] Full OPEN reached with jump: feetRatio=${feetRatio.toStringAsFixed(2)}, peakElevation=${(_peakUpwardDisplacement * 100).toStringAsFixed(1)}%');
            }
          } else {
            // Feet wide + arms up, but user cheated by sliding feet with flat hips
            _emitState(
              journey: TaskJourneyState.shallow,
              coachMessage: 'Jump off the floor! Don\'t just slide feet.',
              isArmsOverhead: isArmsOverhead,
              isFeetWide: isFeetWide,
              feetSpreadRatio: feetRatio,
            );
            return;
          }
        } else if (isArmsLowered && isFeetTogether) {
          // User returned down without ever reaching full open apex -> SHALLOW REP!
          _stage = _JumpingJackStage.closed;
          _lastTransitionTime = now;
          debugPrint('⚠️ [JumpingJacks] Incomplete rep rejected! Feet: ${feetRatio.toStringAsFixed(2)}, Arms overhead: $isArmsOverhead');
          _emitState(
            journey: TaskJourneyState.shallow,
            coachMessage: 'Not counted! Jump feet wider and reach arms overhead!',
            isArmsOverhead: isArmsOverhead,
            isFeetWide: isFeetWide,
            feetSpreadRatio: feetRatio,
          );
          return;
        }

        _emitState(
          journey: TaskJourneyState.counting,
          coachMessage: isArmsOverhead
              ? 'Now jump feet wider!'
              : (isFeetWide ? 'Raise hands higher overhead!' : 'Jump wide and reach up!'),
          isArmsOverhead: isArmsOverhead,
          isFeetWide: isFeetWide,
          feetSpreadRatio: feetRatio,
        );
        break;

      case _JumpingJackStage.openReached:
        if (isArmsLowered && isFeetTogether) {
          if (elapsedMs >= minTransitionDebounceMs) {
            _reps++;
            _stage = _JumpingJackStage.closed;
            _lastTransitionTime = now;
            _peakUpwardDisplacement = 0.0;
            debugPrint('✅ [JumpingJacks] REP COMPLETED! Reps: $_reps / $targetReps');

            if (_reps >= targetReps) {
              _emitState(
                journey: TaskJourneyState.success,
                coachMessage: 'Target Reached! Great Job! 🎉',
                isArmsOverhead: isArmsOverhead,
                isFeetWide: isFeetWide,
                feetSpreadRatio: feetRatio,
              );
              return;
            }
          }
        }

        _emitState(
          journey: TaskJourneyState.counting,
          coachMessage: 'Great! Bring feet together and hands down',
          isArmsOverhead: isArmsOverhead,
          isFeetWide: isFeetWide,
          feetSpreadRatio: feetRatio,
        );
        break;
    }
  }

  void _emitOutOfFrame(String message) {
    stateNotifier.value = stateNotifier.value.copyWith(
      journey: TaskJourneyState.outOfFrame,
      coachMessage: message,
    );
  }

  void _emitState({
    required TaskJourneyState journey,
    required String coachMessage,
    required bool isArmsOverhead,
    required bool isFeetWide,
    required double feetSpreadRatio,
  }) {
    stateNotifier.value = JumpingJacksCounterState(
      journey: journey,
      reps: _reps,
      targetReps: targetReps,
      coachMessage: coachMessage,
      isArmsOverhead: isArmsOverhead,
      isFeetWide: isFeetWide,
      feetSpreadRatio: feetSpreadRatio,
      progress: (_reps / targetReps).clamp(0.0, 1.0),
    );
  }

  void dispose() {
    stateNotifier.dispose();
  }
}
