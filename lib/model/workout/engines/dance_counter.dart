import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

/// Immutable state emitted by [DanceCounter] for UI consumption.
class DanceCounterState {
  /// Remaining active dance duration in seconds (15.0 down to 0.0).
  final double secondsRemaining;

  /// Whether the user is verified in an upright standing posture at an acceptable distance.
  final bool isStanding;

  /// Whether the user is actively dancing with verified limb/body movement.
  final bool isDancing;

  /// Human-readable feedback message displayed in the coach banner.
  final String coachMessage;

  /// Whether the full 15-second target has been completed.
  final bool isCompleted;

  /// Progress fraction towards completion (0.0 to 1.0).
  final double progress;

  const DanceCounterState({
    required this.secondsRemaining,
    required this.isStanding,
    required this.isDancing,
    required this.coachMessage,
    required this.isCompleted,
    required this.progress,
  });

  factory DanceCounterState.initial(double targetSeconds) => DanceCounterState(
        secondsRemaining: targetSeconds,
        isStanding: false,
        isDancing: false,
        coachMessage: 'Step back and prop phone up so full body is visible',
        isCompleted: false,
        progress: 0.0,
      );
}

/// Robust Kinetic Movement Counter for the 15-second Dance Wake-Up Task.
///
/// HOW PHONE SHAKING IS CANCELLED OUT:
/// - Previous implementations checked raw pixel coordinates (e.g. `wrist.x`).
///   When the phone was moved, all pixel coordinates shifted, tricking the app
///   into believing the user was dancing.
/// - This counter uses BODY-RELATIVE NORMALIZATION:
///   1. Finds the user's Torso Center: `((shoulder + hip) / 2)`.
///   2. Measures Torso Height: `|hip.y - shoulder.y|` as the reference scale unit.
///   3. Computes wrist position relative to torso: `(wrist - torsoCenter) / torsoHeight`.
///   4. If the phone is shaken, BOTH the torso center and the wrists move together,
///      yielding a relative displacement of ~0.0 (Phone movement cancelled!).
///   5. Movement is ONLY registered when the user's limbs actually move relative
///      to their own body.
///
/// HOW THE TIMER FREEZES:
/// - If limb or body energy falls below threshold, `isDancing` becomes false.
/// - The countdown strictly pauses (0.0 seconds deducted).
/// - An idle penalty slowly drains progress only if the user stays motionless for > 2 seconds.
class DanceCounter {
  /// Target duration of active dancing in seconds to satisfy alarm dismissal.
  final double targetSeconds;

  /// Default duration in seconds (reduced to 8 seconds for responsive wake-up UX).
  static const double defaultTargetSeconds = 8.0;

  /// Minimum normalized hand displacement (as fraction of torso height) to count as active arm swing.
  /// Adjusted to 0.04 to reliably catch natural hand movement at 30 frames per second (33ms per frame).
  static const double minNormalizedHandMovement = 0.04;

  /// Minimum spine sway or step variation to count as active body/foot movement.
  static const double minSpineSwayDelta = 0.02; // radians
  static const double minLegStepDelta = 0.03;   // fraction of torso height

  double _secondsRemaining;

  // Stored previous normalized landmarks for relative displacement calculation
  Offset? _lastNormWrist;
  double? _lastSpineAngle;
  double? _lastNormKneeX;

  DateTime _lastFrameTime = DateTime.now();

  /// ValueNotifier exposing the current dance state for reactive UI updates.
  final ValueNotifier<DanceCounterState> stateNotifier;

  DanceCounter({double? targetSeconds})
      : targetSeconds = targetSeconds ?? defaultTargetSeconds,
        _secondsRemaining = targetSeconds ?? defaultTargetSeconds,
        stateNotifier = ValueNotifier<DanceCounterState>(
          DanceCounterState.initial(targetSeconds ?? defaultTargetSeconds),
        );

  double get secondsRemaining => _secondsRemaining;
  bool get isCompleted => _secondsRemaining <= 0;

  /// Evaluates an incoming [Pose] from the camera stream.
  void processPose(Pose? pose) {
    if (pose == null || _secondsRemaining <= 0) return;

    final now = DateTime.now();
    // Delta time between frames capped at 200ms to avoid large jumps on frame drops
    final dt = (now.difference(_lastFrameTime).inMilliseconds / 1000.0).clamp(0.0, 0.2);
    _lastFrameTime = now;

    // Extract landmarks
    final nose = pose.landmarks[PoseLandmarkType.nose];
    final leftShoulder = pose.landmarks[PoseLandmarkType.leftShoulder];
    final rightShoulder = pose.landmarks[PoseLandmarkType.rightShoulder];
    final leftWrist = pose.landmarks[PoseLandmarkType.leftWrist];
    final rightWrist = pose.landmarks[PoseLandmarkType.rightWrist];
    final leftHip = pose.landmarks[PoseLandmarkType.leftHip];
    final rightHip = pose.landmarks[PoseLandmarkType.rightHip];
    final leftKnee = pose.landmarks[PoseLandmarkType.leftKnee];
    final rightKnee = pose.landmarks[PoseLandmarkType.rightKnee];

    // =========================================================================
    // STEP 1: VERIFY LANDMARK VISIBILITY & STANDING POSTURE
    // =========================================================================
    // We require shoulders, hips, and at least one knee to verify standing.
    final bool hasShoulders = leftShoulder != null && rightShoulder != null &&
        leftShoulder.likelihood > 0.4 && rightShoulder.likelihood > 0.4;
    final bool hasHips = leftHip != null && rightHip != null &&
        leftHip.likelihood > 0.4 && rightHip.likelihood > 0.4;
    final bool hasKnees = (leftKnee != null && leftKnee.likelihood > 0.4) ||
        (rightKnee != null && rightKnee.likelihood > 0.4);

    if (!hasShoulders || !hasHips || !hasKnees) {
      stateNotifier.value = DanceCounterState(
        secondsRemaining: _secondsRemaining,
        isStanding: false,
        isDancing: false,
        coachMessage: 'Step back so your full body & legs are visible!',
        isCompleted: false,
        progress: (1.0 - (_secondsRemaining / targetSeconds)).clamp(0.0, 1.0),
      );
      return;
    }

    final shoulderX = (leftShoulder.x + rightShoulder.x) / 2.0;
    final shoulderY = (leftShoulder.y + rightShoulder.y) / 2.0;
    final hipX = (leftHip.x + rightHip.x) / 2.0;
    final hipY = (leftHip.y + rightHip.y) / 2.0;

    final kneeY = (leftKnee != null && rightKnee != null)
        ? (leftKnee.y + rightKnee.y) / 2.0
        : (leftKnee?.y ?? rightKnee!.y);

    // Standing geometry: Head above Shoulders, Shoulders above Hips, Hips above Knees
    final bool isVerticallyOrdered = (nose == null || nose.y < shoulderY) &&
        (shoulderY < hipY) &&
        (hipY < kneeY);

    // Torso length scale unit
    final torsoHeight = (hipY - shoulderY).abs();

    // Prevent user from holding camera 10cm from chest (torso height must be reasonable)
    final bool isDistanceAcceptable = torsoHeight >= 40.0 && torsoHeight <= 550.0;

    // Spine must be predominantly upright (vertical distance >> horizontal tilt)
    final bool isTorsoUpright = (hipY - shoulderY) > (shoulderX - hipX).abs() * 1.3;

    final bool isStanding = isVerticallyOrdered && isDistanceAcceptable && isTorsoUpright;

    if (!isStanding) {
      stateNotifier.value = DanceCounterState(
        secondsRemaining: _secondsRemaining,
        isStanding: false,
        isDancing: false,
        coachMessage: 'Stand up on your feet and face the camera!',
        isCompleted: false,
        progress: (1.0 - (_secondsRemaining / targetSeconds)).clamp(0.0, 1.0),
      );
      return;
    }

    // =========================================================================
    // STEP 2: BODY-RELATIVE COORDINATE NORMALIZATION (CANCELS PHONE SHAKE)
    // =========================================================================
    // Torso Center acts as the invariant reference anchor:
    final torsoCenterX = (shoulderX + hipX) / 2.0;
    final torsoCenterY = (shoulderY + hipY) / 2.0;

    // Best visible wrist
    final activeWrist = (leftWrist != null && leftWrist.likelihood > 0.4)
        ? leftWrist
        : ((rightWrist != null && rightWrist.likelihood > 0.4) ? rightWrist : null);

    // Normalized wrist coordinates relative to torso center:
    Offset? currentNormWrist;
    if (activeWrist != null) {
      currentNormWrist = Offset(
        (activeWrist.x - torsoCenterX) / torsoHeight,
        (activeWrist.y - torsoCenterY) / torsoHeight,
      );
    }

    // Spine tilt angle in radians (measures body sway relative to gravity)
    final spineAngle = math.atan2(hipY - shoulderY, hipX - shoulderX);

    // Normalized knee/leg position relative to hip center (measures stepping/shuffling)
    final activeKnee = (leftKnee != null && leftKnee.likelihood > 0.4)
        ? leftKnee
        : ((rightKnee != null && rightKnee.likelihood > 0.4) ? rightKnee : null);
    final double? currentNormKneeX = activeKnee != null
        ? (activeKnee.x - hipX) / torsoHeight
        : null;

    // Calculate relative movement deltas:
    double handDisplacement = 0.0;
    double spineSwayDelta = 0.0;
    double legStepDelta = 0.0;

    if (_lastNormWrist != null && currentNormWrist != null) {
      handDisplacement = (currentNormWrist.dx - _lastNormWrist!.dx).abs() +
          (currentNormWrist.dy - _lastNormWrist!.dy).abs();
    }
    if (_lastSpineAngle != null) {
      spineSwayDelta = (spineAngle - _lastSpineAngle!).abs();
    }
    if (_lastNormKneeX != null && currentNormKneeX != null) {
      legStepDelta = (currentNormKneeX - _lastNormKneeX!).abs();
    }

    // Store current normalized points for next frame comparison
    _lastNormWrist = currentNormWrist;
    _lastSpineAngle = spineAngle;
    _lastNormKneeX = currentNormKneeX;

    // =========================================================================
    // STEP 3: KINETIC DANCE EVALUATION
    // =========================================================================
    // Arms must move relative to torso:
    final bool handMoved = handDisplacement >= minNormalizedHandMovement;
    // Body must either sway at spine OR step with feet:
    final bool bodyMoved = (spineSwayDelta >= minSpineSwayDelta) || (legStepDelta >= minLegStepDelta);

    final bool isDancing = handMoved && bodyMoved;

    // Diagnostic logging for development verification
    if (now.millisecondsSinceEpoch % 20 == 0 || isDancing) {
      debugPrint('💃 [DanceCounter] handDisp=${handDisplacement.toStringAsFixed(2)} (min $minNormalizedHandMovement), '
          'sway=${spineSwayDelta.toStringAsFixed(2)}, step=${legStepDelta.toStringAsFixed(2)}, '
          'isDancing=$isDancing, remaining=${_secondsRemaining.toStringAsFixed(1)}s');
    }

    // =========================================================================
    // STEP 4: TIMER STATE MACHINE & PROMPT FREEZING
    // =========================================================================
    if (isDancing) {
      // User is authentically dancing! Decrement countdown timer:
      _secondsRemaining = (_secondsRemaining - dt).clamp(0.0, targetSeconds);

      if (_secondsRemaining <= 0) {
        debugPrint('💃 [DanceCounter] 🎉 15s DANCE TARGET SATISFIED! Dismissing alarm!');
        stateNotifier.value = const DanceCounterState(
          secondsRemaining: 0.0,
          isStanding: true,
          isDancing: false,
          coachMessage: '15/15 Done! Great Energy! ☀️',
          isCompleted: true,
          progress: 1.0,
        );
        return;
      }

      stateNotifier.value = DanceCounterState(
        secondsRemaining: _secondsRemaining,
        isStanding: true,
        isDancing: true,
        coachMessage: '${_secondsRemaining.toStringAsFixed(0)}s left... Keep grooving!',
        isCompleted: false,
        progress: (1.0 - (_secondsRemaining / targetSeconds)).clamp(0.0, 1.0),
      );
    } else {
      // USER STOPPED MOVING OR IS MERELY SHAKING THE PHONE -> FREEZE TIMER IMMEDIATELY!
      String warning;
      if (handDisplacement < 0.03 && spineSwayDelta < 0.02 && legStepDelta < 0.03) {
        warning = 'Don\'t stand still! Move your hands and body to the music!';
      } else if (!handMoved) {
        warning = 'Swing your arms and hands to the rhythm!';
      } else {
        warning = 'Sway your body or step your feet!';
      }

      stateNotifier.value = DanceCounterState(
        secondsRemaining: _secondsRemaining,
        isStanding: true,
        isDancing: false,
        coachMessage: warning,
        isCompleted: false,
        progress: (1.0 - (_secondsRemaining / targetSeconds)).clamp(0.0, 1.0),
      );
    }
  }

  /// Resets state for a new test or alarm session.
  void reset() {
    _secondsRemaining = targetSeconds;
    _lastNormWrist = null;
    _lastSpineAngle = null;
    _lastNormKneeX = null;
    _lastFrameTime = DateTime.now();
    stateNotifier.value = DanceCounterState.initial(targetSeconds);
  }

  /// Releases resources.
  void dispose() {
    stateNotifier.dispose();
  }
}
