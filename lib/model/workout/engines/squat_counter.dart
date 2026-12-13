import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import '../pose_data.dart';
import '../task_journey_state.dart';

/// State representation emitted by [SquatCounter] for UI consumption.
///
/// Encapsulates the current state machine journey, completed rep count,
/// live coach feedback message, and the real-time knee angle for on-device diagnostics.
class SquatCounterState {
  /// The current state lifecycle (ready, counting, shallow, outOfFrame, success).
  final TaskJourneyState journey;

  /// The number of completed valid squats.
  final int reps;

  /// Human-readable coach feedback copy to display in the UI banner.
  final String coachMessage;

  /// The most recent computed knee angle in degrees (standing ~160-180°, squat depth <=100°).
  final double currentKneeAngle;

  const SquatCounterState({
    required this.journey,
    required this.reps,
    required this.coachMessage,
    this.currentKneeAngle = 180.0,
  });

  /// Creates a copy of this state with specified fields updated.
  SquatCounterState copyWith({
    TaskJourneyState? journey,
    int? reps,
    String? coachMessage,
    double? currentKneeAngle,
  }) {
    return SquatCounterState(
      journey: journey ?? this.journey,
      reps: reps ?? this.reps,
      coachMessage: coachMessage ?? this.coachMessage,
      currentKneeAngle: currentKneeAngle ?? this.currentKneeAngle,
    );
  }
}

/// Internal stage tracking the user's progression through a single squat rep cycle.
enum _SquatStage {
  /// User is standing upright (knee angle >= 160°).
  standing,

  /// User is bending knees and descending (knee angle dropped < 140°).
  descending,

  /// User successfully crossed the depth threshold (knee angle <= 100°).
  bottomReached,
}

/// Squat rep-counter state machine implementing hysteresis and honesty rules.
///
/// Implements the requirements of `FLUTTER_POSE_DETECTION_POC.md` §8 & `HANDOFF.md` §9.3:
///
/// 1. **Knee Angle Calculation**:
///    Uses 3-point angle formula at the knee vertex formed by vectors `knee->hip`
///    and `knee->ankle` via vector dot-product / `atan2`.
///
/// 2. **Hysteresis Cycle**:
///    Standing upright (>=160°) -> Descending -> Bottom depth (<=100°) -> Standing upright (>=160°).
///    Only a full, unbroken cycle increments the rep count. Once counted, reps are never un-counted.
///
/// 3. **Honesty Rules**:
///    - **Shallow squat**: If the user descends (<140°) and returns to standing (>=160°)
///      WITHOUT ever passing the depth threshold (<=100°), emit [TaskJourneyState.shallow]
///      with copy "Not counted. Go a little lower." Rep count does NOT increment.
///    - **Out-of-frame**: If hip, knee, or ankle landmarks are missing or confidence < 0.5,
///      emit [TaskJourneyState.outOfFrame] with copy "Step back into view."
///      PROGRESS AND IN-FLIGHT CYCLE STAGE ARE FROZEN (neither incremented nor reset).
///      Resumes seamlessly when confidence returns.
///    - **Completion**: Reaching 5 reps triggers [TaskJourneyState.success].
class SquatCounter {
  /// Target number of reps to complete the exercise session.
  final int targetReps;

  SquatCounter({this.targetReps = 5});

  /// Minimum landmark confidence required to trust a joint.
  static const double minJointLikelihood = 0.5;

  /// Knee angle indicating an upright standing posture (~160° - 180°).
  static const double standingAngleThreshold = 160.0;

  /// Knee angle indicating a full, valid parallel squat depth (<= 90°).
  /// Enforces true parallel depth so holding halfway down (~100°-130°) is not counted.
  static const double depthAngleThreshold = 90.0;

  /// Knee angle threshold where descent begins (< 140°).
  static const double descentStartThreshold = 140.0;

  _SquatStage _stage = _SquatStage.standing;
  int _reps = 0;

  /// Notifier exposing the immutable state for UI listeners.
  final ValueNotifier<SquatCounterState> stateNotifier =
      ValueNotifier<SquatCounterState>(
    const SquatCounterState(
      journey: TaskJourneyState.ready,
      reps: 0,
      coachMessage: 'Step back so your full body is visible.',
    ),
  );

  /// Evaluates an incoming [SquatPoseFrame] from the camera pipeline.
  void processFrame(SquatPoseFrame frame) {
    // If workout target already achieved, maintain success state
    if (_reps >= targetReps) {
      if (stateNotifier.value.journey != TaskJourneyState.success) {
        stateNotifier.value = stateNotifier.value.copyWith(
          journey: TaskJourneyState.success,
          reps: _reps,
          coachMessage: '5 / 5 Done! Workout Complete ✅',
        );
      }
      return;
    }

    // 1. Honesty Check: Out-of-frame detection
    final hip = frame.hip;
    final knee = frame.knee;
    final ankle = frame.ankle;

    final bool isConfident = hip != null &&
        knee != null &&
        ankle != null &&
        hip.likelihood >= minJointLikelihood &&
        knee.likelihood >= minJointLikelihood &&
        ankle.likelihood >= minJointLikelihood;

    if (!isConfident) {
      // Landmark lost or obscured: freeze stage and rep count, notify UI
      if (stateNotifier.value.journey != TaskJourneyState.outOfFrame) {
        stateNotifier.value = stateNotifier.value.copyWith(
          journey: TaskJourneyState.outOfFrame,
          coachMessage: 'Step back into view.',
        );
      }
      return;
    }

    // 2. Compute Knee Angle (hip -> knee -> ankle 3-point angle)
    final angle = _calculateAngle(
      aX: hip.x, aY: hip.y,
      bX: knee.x, bY: knee.y,
      cX: ankle.x, cY: ankle.y,
    );

    // 3. Drive the Hysteresis State Machine
    _updateStateWithAngle(angle);
  }

  void _updateStateWithAngle(double angle) {
    // Recover from outOfFrame or initial ready state into active counting
    if (stateNotifier.value.journey == TaskJourneyState.outOfFrame ||
        stateNotifier.value.journey == TaskJourneyState.ready) {
      stateNotifier.value = stateNotifier.value.copyWith(
        journey: TaskJourneyState.counting,
        coachMessage: _reps == 0 ? 'Squat down when ready!' : 'Keep going!',
        currentKneeAngle: angle,
      );
    }

    switch (_stage) {
      case _SquatStage.standing:
        // Begin descent once angle drops below descent threshold
        if (angle < descentStartThreshold) {
          _stage = _SquatStage.descending;
        }
        break;

      case _SquatStage.descending:
        if (angle <= depthAngleThreshold) {
          // Passed valid depth! Transition to bottom reached
          _stage = _SquatStage.bottomReached;
        } else if (angle >= standingAngleThreshold) {
          // Returned to standing without ever crossing depth threshold -> Shallow squat!
          _stage = _SquatStage.standing;
          stateNotifier.value = stateNotifier.value.copyWith(
            journey: TaskJourneyState.shallow,
            coachMessage: 'Not counted. Go a little lower.',
            currentKneeAngle: angle,
          );
          return;
        }
        break;

      case _SquatStage.bottomReached:
        if (angle >= standingAngleThreshold) {
          // Full rep completed: standing -> depth reached -> standing
          _reps += 1;
          _stage = _SquatStage.standing;

          if (_reps >= targetReps) {
            stateNotifier.value = stateNotifier.value.copyWith(
              journey: TaskJourneyState.success,
              reps: _reps,
              coachMessage: '5 / 5 Done! Workout Complete ✅',
              currentKneeAngle: angle,
            );
            return;
          } else {
            stateNotifier.value = stateNotifier.value.copyWith(
              journey: TaskJourneyState.counting,
              reps: _reps,
              coachMessage: 'Good rep! Stand tall and repeat.',
              currentKneeAngle: angle,
            );
            return;
          }
        }
        break;
    }

    // Clear transient shallow feedback on subsequent downward movement
    if (stateNotifier.value.journey == TaskJourneyState.shallow) {
      if (angle < standingAngleThreshold) {
        stateNotifier.value = stateNotifier.value.copyWith(
          journey: TaskJourneyState.counting,
          coachMessage: 'Squat down smoothly.',
          currentKneeAngle: angle,
        );
      }
    } else {
      stateNotifier.value = stateNotifier.value.copyWith(
        currentKneeAngle: angle,
      );
    }
  }

  /// Calculates the 3-point angle ABC at vertex B in degrees.
  static double _calculateAngle({
    required double aX,
    required double aY,
    required double bX,
    required double bY,
    required double cX,
    required double cY,
  }) {
    final v1x = aX - bX;
    final v1y = aY - bY;
    final v2x = cX - bX;
    final v2y = cY - bY;

    final dot = v1x * v2x + v1y * v2y;
    final mag1 = math.sqrt(v1x * v1x + v1y * v1y);
    final mag2 = math.sqrt(v2x * v2x + v2y * v2y);

    if (mag1 == 0 || mag2 == 0) return 180.0;
    final cosVal = (dot / (mag1 * mag2)).clamp(-1.0, 1.0);
    return math.acos(cosVal) * (180.0 / math.pi);
  }

  /// Resets the counter state machine to 0 reps and ready state.
  void reset() {
    _stage = _SquatStage.standing;
    _reps = 0;
    stateNotifier.value = const SquatCounterState(
      journey: TaskJourneyState.ready,
      reps: 0,
      coachMessage: 'Step back so your full body is visible.',
      currentKneeAngle: 180.0,
    );
  }

  void dispose() {
    stateNotifier.dispose();
  }
}
