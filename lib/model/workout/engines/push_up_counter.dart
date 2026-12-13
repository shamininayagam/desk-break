import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import '../pose_data.dart';
import '../task_journey_state.dart';

/// State representation emitted by [PushUpCounter] for UI consumption.
///
/// Encapsulates the current state machine journey, completed rep count (target 4),
/// live coach feedback message, and the real-time elbow angle for on-device diagnostics.
class PushUpCounterState {
  /// The current state lifecycle (ready, counting, shallow, outOfFrame, success).
  final TaskJourneyState journey;

  /// The number of completed valid push-ups (0 to 4).
  final int reps;

  /// Human-readable coach feedback copy to display in the UI banner.
  final String coachMessage;

  /// The most recent computed elbow angle in degrees (plank ~150-180°, chest depth <=90°).
  final double currentElbowAngle;

  /// Angle of the torso relative to horizontal ground (degrees).
  final double torsoAngle;

  /// Interior angle at the hip vertex (shoulder -> hip -> knee).
  final double hipAngle;

  /// Whether the torso is safely horizontal (< 38° incline).
  final bool isTorsoHorizontal;

  /// Whether the body plank line is rigid without excessive waist flexion (hip >= 135°).
  final bool isPlankRigid;

  const PushUpCounterState({
    required this.journey,
    required this.reps,
    required this.coachMessage,
    this.currentElbowAngle = 180.0,
    this.torsoAngle = 0.0,
    this.hipAngle = 180.0,
    this.isTorsoHorizontal = true,
    this.isPlankRigid = true,
  });

  /// Creates a copy of this state with specified fields updated.
  PushUpCounterState copyWith({
    TaskJourneyState? journey,
    int? reps,
    String? coachMessage,
    double? currentElbowAngle,
    double? torsoAngle,
    double? hipAngle,
    bool? isTorsoHorizontal,
    bool? isPlankRigid,
  }) {
    return PushUpCounterState(
      journey: journey ?? this.journey,
      reps: reps ?? this.reps,
      coachMessage: coachMessage ?? this.coachMessage,
      currentElbowAngle: currentElbowAngle ?? this.currentElbowAngle,
      torsoAngle: torsoAngle ?? this.torsoAngle,
      hipAngle: hipAngle ?? this.hipAngle,
      isTorsoHorizontal: isTorsoHorizontal ?? this.isTorsoHorizontal,
      isPlankRigid: isPlankRigid ?? this.isPlankRigid,
    );
  }
}


/// Internal stage tracking progression through a single push-up rep cycle.
enum _PushUpStage {
  /// User is in starting plank position with arms extended (elbow angle >= 150°).
  plank,

  /// User is bending elbows and descending toward floor (elbow angle dropped < 135°).
  descending,

  /// User successfully broke chest depth threshold (elbow angle <= 90°).
  bottomReached,
}

/// Push-up rep-counter state machine implementing hysteresis and honesty rules.
///
/// Implements kinematic requirements for the 4-push-up alarm dismissal task:
///
/// 1. **Elbow Angle Calculation**:
///    Uses 3-point angle formula at the elbow vertex formed by vectors `elbow->shoulder`
///    and `elbow->wrist` via vector dot-product / `atan2`.
///
/// 2. **Hysteresis Cycle**:
///    Plank (>=150°) -> Descending (<135°) -> Bottom depth (<=90°) -> Plank (>=150°).
///    Only a full, unbroken cycle increments the rep count. Target is exactly 4 reps.
///
/// 3. **Honesty Rules**:
///    - **Shallow push-up**: If the user descends (<135°) and returns to plank (>=150°)
///      WITHOUT ever passing the depth threshold (<=90°), emit [TaskJourneyState.shallow]
///      with copy "Not counted. Lower your chest deeper." Rep count does NOT increment.
///    - **Out-of-frame**: If shoulder, elbow, or wrist landmarks are missing or confidence < 0.5,
///      emit [TaskJourneyState.outOfFrame] with copy "Place phone on floor facing your upper body."
///      PROGRESS AND IN-FLIGHT CYCLE STAGE ARE FROZEN (neither incremented nor reset).
///    - **Completion**: Reaching 4 reps triggers [TaskJourneyState.success], unlocking alarm dismissal.
class PushUpCounter {
  /// Target number of push-up reps to satisfy alarm dismissal.
  final int targetReps;

  /// Default target reps if unspecified.
  static const int defaultTargetReps = 2;

  PushUpCounter({int? targetReps}) : targetReps = targetReps ?? defaultTargetReps;

  /// Minimum landmark confidence required to trust a joint.
  static const double minJointLikelihood = 0.5;

  /// Elbow angle indicating a locked-out plank posture (~150° - 180°).
  static const double plankAngleThreshold = 150.0;

  /// Elbow angle indicating a full, valid push-up depth (<= 90°).
  static const double depthAngleThreshold = 90.0;

  /// Elbow angle threshold where descent begins (< 135°).
  static const double descentStartThreshold = 135.0;

  /// Maximum torso incline angle relative to horizontal floor (<= 38°).
  /// Rejects standing or sitting upright where torso incline is > 45°.
  static const double maxTorsoInclineWithGround = 38.0;

  /// Minimum hip angle (shoulder -> hip -> knee) to ensure straight plank (>= 130°).
  /// Rejects bending at the waist, downward dog, and butt pikes.
  static const double minPlankHipAngle = 130.0;

  /// Minimum confidence likelihood for trunk landmarks (hip, knee).
  static const double minTrunkJointLikelihood = 0.35;

  _PushUpStage _stage = _PushUpStage.plank;
  int _reps = 0;

  /// Notifier exposing the immutable state for UI listeners.
  final ValueNotifier<PushUpCounterState> stateNotifier =
      ValueNotifier<PushUpCounterState>(
    const PushUpCounterState(
      journey: TaskJourneyState.ready,
      reps: 0,
      coachMessage: 'Get into plank position with phone facing your side.',
    ),
  );

  /// Evaluates an incoming [PushUpPoseFrame] from the camera pipeline.
  void processFrame(PushUpPoseFrame frame) {
    // If workout target already achieved, maintain success state
    if (_reps >= targetReps) {
      if (stateNotifier.value.journey != TaskJourneyState.success) {
        stateNotifier.value = stateNotifier.value.copyWith(
          journey: TaskJourneyState.success,
          reps: _reps,
          coachMessage: '$_reps / $targetReps Done! Great Work ✅',
        );
      }
      return;
    }

    // 1. Honesty Check: Out-of-frame detection
    final shoulder = frame.shoulder;
    final elbow = frame.elbow;
    final wrist = frame.wrist;
    final hip = frame.hip;
    final knee = frame.knee;

    final bool isConfident = shoulder != null &&
        elbow != null &&
        wrist != null &&
        hip != null &&
        shoulder.likelihood >= minJointLikelihood &&
        elbow.likelihood >= minJointLikelihood &&
        wrist.likelihood >= minJointLikelihood &&
        hip.likelihood >= minTrunkJointLikelihood;

    if (!isConfident) {
      // Upper body or hip lost: freeze stage and rep count, notify UI
      if (stateNotifier.value.journey != TaskJourneyState.outOfFrame) {
        stateNotifier.value = stateNotifier.value.copyWith(
          journey: TaskJourneyState.outOfFrame,
          coachMessage: 'Place phone on floor facing your side (5-6 ft away).',
        );
      }
      return;
    }

    // 2. Gate 1: Check Torso Orientation (must be horizontal to floor)
    final double torsoAngle = _calculateTorsoIncline(shoulder, hip);
    final bool isTorsoHorizontal = torsoAngle <= maxTorsoInclineWithGround;

    if (!isTorsoHorizontal) {
      // User is sitting, standing, or kneeling upright: block reps and reset cycle
      _stage = _PushUpStage.plank;
      stateNotifier.value = stateNotifier.value.copyWith(
        coachMessage: 'Lie down in horizontal plank position on the floor.',
        torsoAngle: torsoAngle,
        isTorsoHorizontal: false,
      );
      return;
    }

    // 3. Gate 2: Check Plank Rigidity / Hip Alignment (rejects waist bending)
    double hipAngle = 180.0;
    bool isPlankRigid = true;

    if (knee != null && knee.likelihood >= minTrunkJointLikelihood) {
      hipAngle = _calculateAngle(
        aX: shoulder.x, aY: shoulder.y,
        bX: hip.x, bY: hip.y,
        cX: knee.x, cY: knee.y,
      );
      isPlankRigid = hipAngle >= minPlankHipAngle;

      if (!isPlankRigid) {
        // User is bending at waist or sagging: pause cycle
        stateNotifier.value = stateNotifier.value.copyWith(
          coachMessage: 'Keep your body straight. Do not bend at the hips.',
          hipAngle: hipAngle,
          torsoAngle: torsoAngle,
          isTorsoHorizontal: true,
          isPlankRigid: false,
        );
        return;
      }
    }

    // 4. Compute Elbow Angle (shoulder -> elbow -> wrist 3-point angle)
    final angle = _calculateAngle(
      aX: shoulder.x, aY: shoulder.y,
      bX: elbow.x, bY: elbow.y,
      cX: wrist.x, cY: wrist.y,
    );

    // 5. Drive the Hysteresis State Machine
    _updateStateWithAngle(
      angle: angle,
      torsoAngle: torsoAngle,
      hipAngle: hipAngle,
      isTorsoHorizontal: isTorsoHorizontal,
      isPlankRigid: isPlankRigid,
    );
  }

  void _updateStateWithAngle({
    required double angle,
    required double torsoAngle,
    required double hipAngle,
    required bool isTorsoHorizontal,
    required bool isPlankRigid,
  }) {
    // Recover from outOfFrame or initial ready state into active counting
    if (stateNotifier.value.journey == TaskJourneyState.outOfFrame ||
        stateNotifier.value.journey == TaskJourneyState.ready) {
      stateNotifier.value = stateNotifier.value.copyWith(
        journey: TaskJourneyState.counting,
        coachMessage: _reps == 0 ? 'Lower your chest when ready!' : 'Keep going!',
        currentElbowAngle: angle,
        torsoAngle: torsoAngle,
        hipAngle: hipAngle,
        isTorsoHorizontal: isTorsoHorizontal,
        isPlankRigid: isPlankRigid,
      );
    }

    switch (_stage) {
      case _PushUpStage.plank:
        if (angle <= depthAngleThreshold) {
          // Rapid descent directly reached full depth
          _stage = _PushUpStage.bottomReached;
          debugPrint('💪 [PushUpCounter] 🎯 Bottom reached directly: elbow=${angle.toStringAsFixed(1)}°');
        } else if (angle < descentStartThreshold) {
          _stage = _PushUpStage.descending;
          debugPrint('💪 [PushUpCounter] ⬇️ Descent started: elbow=${angle.toStringAsFixed(1)}°, torso=${torsoAngle.toStringAsFixed(1)}°');
        }
        break;

      case _PushUpStage.descending:
        if (angle <= depthAngleThreshold) {
          // Passed valid chest depth! Transition to bottom reached
          _stage = _PushUpStage.bottomReached;
          debugPrint('💪 [PushUpCounter] 🎯 Bottom reached: elbow=${angle.toStringAsFixed(1)}°');
        } else if (angle >= plankAngleThreshold) {
          // Returned to plank without ever crossing depth threshold -> Shallow push-up!
          _stage = _PushUpStage.plank;
          debugPrint('⚠️ [PushUpCounter] Shallow rep rejected: elbow=${angle.toStringAsFixed(1)}°');
          stateNotifier.value = stateNotifier.value.copyWith(
            journey: TaskJourneyState.shallow,
            coachMessage: 'Not counted. Lower your chest deeper.',
            currentElbowAngle: angle,
            torsoAngle: torsoAngle,
            hipAngle: hipAngle,
            isTorsoHorizontal: isTorsoHorizontal,
            isPlankRigid: isPlankRigid,
          );
          return;
        }
        break;

      case _PushUpStage.bottomReached:
        if (angle >= plankAngleThreshold) {
          // Full rep completed: plank -> depth reached -> plank
          _reps += 1;
          _stage = _PushUpStage.plank;
          debugPrint('💪 [PushUpCounter] ✅ REP COMPLETED! Reps: $_reps / $targetReps');

          if (_reps >= targetReps) {
            stateNotifier.value = stateNotifier.value.copyWith(
              journey: TaskJourneyState.success,
              reps: _reps,
              coachMessage: '$_reps / $targetReps Done! Great Work ✅',
              currentElbowAngle: angle,
              torsoAngle: torsoAngle,
              hipAngle: hipAngle,
              isTorsoHorizontal: isTorsoHorizontal,
              isPlankRigid: isPlankRigid,
            );
            return;
          } else {
            stateNotifier.value = stateNotifier.value.copyWith(
              journey: TaskJourneyState.counting,
              reps: _reps,
              coachMessage: 'Good rep! Push up and repeat.',
              currentElbowAngle: angle,
              torsoAngle: torsoAngle,
              hipAngle: hipAngle,
              isTorsoHorizontal: isTorsoHorizontal,
              isPlankRigid: isPlankRigid,
            );
            return;
          }
        }
        break;
    }

    // Clear transient shallow feedback on subsequent downward movement
    if (stateNotifier.value.journey == TaskJourneyState.shallow) {
      if (angle < plankAngleThreshold) {
        stateNotifier.value = stateNotifier.value.copyWith(
          journey: TaskJourneyState.counting,
          coachMessage: 'Lower down smoothly.',
          currentElbowAngle: angle,
          torsoAngle: torsoAngle,
          hipAngle: hipAngle,
          isTorsoHorizontal: isTorsoHorizontal,
          isPlankRigid: isPlankRigid,
        );
      }
    } else {
      stateNotifier.value = stateNotifier.value.copyWith(
        currentElbowAngle: angle,
        torsoAngle: torsoAngle,
        hipAngle: hipAngle,
        isTorsoHorizontal: isTorsoHorizontal,
        isPlankRigid: isPlankRigid,
      );
    }
  }

  /// Calculates the angle in degrees of the torso vector relative to horizontal ground.
  /// 0° is completely flat on the floor, 90° is fully upright (standing/sitting).
  double _calculateTorsoIncline(PoseJoint shoulder, PoseJoint hip) {
    final double dx = (shoulder.x - hip.x).abs();
    final double dy = (shoulder.y - hip.y).abs();
    if (dx == 0.0) return 90.0;
    return math.atan2(dy, dx) * (180.0 / math.pi);
  }


  /// Calculates the interior 2D angle in degrees formed at vertex [B] (elbow)
  /// by endpoints [A] (shoulder) and [C] (wrist).
  ///
  /// Uses vector dot-product:
  ///   cos(theta) = (BA · BC) / (|BA| * |BC|)
  /// Clamped to [-1.0, 1.0] to prevent NaN domain errors from precision drift.
  double _calculateAngle({
    required double aX,
    required double aY,
    required double bX,
    required double bY,
    required double cX,
    required double cY,
  }) {
    // Vector BA (from vertex B to point A)
    final double baX = aX - bX;
    final double baY = aY - bY;

    // Vector BC (from vertex B to point C)
    final double bcX = cX - bX;
    final double bcY = cY - bY;

    // Dot product
    final double dotProduct = (baX * bcX) + (baY * bcY);

    // Magnitudes
    final double magBA = math.sqrt((baX * baX) + (baY * baY));
    final double magBC = math.sqrt((bcX * bcX) + (bcY * bcY));

    // Avoid division by zero if joints overlap
    if (magBA == 0.0 || magBC == 0.0) return 180.0;

    // Cosine of angle clamped to valid domain
    final double cosine = (dotProduct / (magBA * magBC)).clamp(-1.0, 1.0);

    // Angle in radians converted to degrees
    return math.acos(cosine) * (180.0 / math.pi);
  }

  /// Resets rep count and cycle stage for a new session.
  void reset() {
    _reps = 0;
    _stage = _PushUpStage.plank;
    stateNotifier.value = const PushUpCounterState(
      journey: TaskJourneyState.ready,
      reps: 0,
      coachMessage: 'Get into plank position with phone facing your side.',
    );
  }

  /// Disposes the underlying notifier.
  void dispose() {
    stateNotifier.dispose();
  }
}
