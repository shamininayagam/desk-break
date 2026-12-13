import 'package:flutter/foundation.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

/// The two discrete states of a hand raise cycle.
enum HandRaiseState {
  /// The user's hand is lowered near or below shoulder level.
  lowered,

  /// The user's hand is raised above head/nose level.
  raised,
}

/// Result of evaluating a video frame for hand raise detection.
class HandRaiseResult {
  /// The current discrete movement state.
  final HandRaiseState state;

  /// The total number of verified, completed hand raise repetitions.
  final int repCount;

  /// Human-readable feedback displayed to guide the user.
  final String feedback;

  /// Whether a valid upper body pose was detected in the frame.
  final bool isTrackingValid;

  /// Whether the target number of repetitions has been reached.
  final bool isTargetReached;

  /// Progress fraction towards target (0.0 to 1.0).
  final double progress;

  const HandRaiseResult({
    required this.state,
    required this.repCount,
    required this.feedback,
    required this.isTrackingValid,
    required this.isTargetReached,
    required this.progress,
  });

  factory HandRaiseResult.initial(int targetReps) => HandRaiseResult(
        state: HandRaiseState.lowered,
        repCount: 0,
        feedback: 'Raise your hand above your head to begin',
        isTrackingValid: false,
        isTargetReached: false,
        progress: 0.0,
      );
}

/// Stateful hysteresis counter for hand raise repetitions.
///
/// Implements a two-phase state machine:
/// 1. [HandRaiseState.lowered]: Waiting for wrist to rise above nose level.
/// 2. [HandRaiseState.raised]: Hand verified high. Waiting for wrist to descend below shoulder.
/// 3. Completion: When wrist descends below shoulder, repCount increments by 1.
class HandRaiseCounter {
  final int targetReps;

  HandRaiseState _state = HandRaiseState.lowered;
  int _repCount = 0;
  DateTime _lastTransitionTime = DateTime.now();

  static const int _minTransitionMs = 250;
  static const double _minLandmarkConfidence = 0.5;

  HandRaiseCounter({this.targetReps = 5});

  int get repCount => _repCount;
  HandRaiseState get state => _state;
  bool get isTargetReached => _repCount >= targetReps;

  /// Resets the counter to initial state.
  void reset() {
    _state = HandRaiseState.lowered;
    _repCount = 0;
    _lastTransitionTime = DateTime.now();
  }

  /// Processes a detected [Pose] and updates the state machine.
  HandRaiseResult processPose(Pose? pose) {
    if (pose == null || isTargetReached) {
      return HandRaiseResult(
        state: _state,
        repCount: _repCount,
        feedback: isTargetReached
            ? 'Target completed! Great job!'
            : 'Position yourself so your upper body is visible',
        isTrackingValid: false,
        isTargetReached: isTargetReached,
        progress: (_repCount / targetReps).clamp(0.0, 1.0),
      );
    }

    final nose = pose.landmarks[PoseLandmarkType.nose];
    final leftShoulder = pose.landmarks[PoseLandmarkType.leftShoulder];
    final rightShoulder = pose.landmarks[PoseLandmarkType.rightShoulder];
    final leftWrist = pose.landmarks[PoseLandmarkType.leftWrist];
    final rightWrist = pose.landmarks[PoseLandmarkType.rightWrist];

    // Verify key upper body reference landmarks
    final hasReference = (leftShoulder != null && leftShoulder.likelihood >= _minLandmarkConfidence) ||
        (rightShoulder != null && rightShoulder.likelihood >= _minLandmarkConfidence) ||
        (nose != null && nose.likelihood >= _minLandmarkConfidence);

    if (!hasReference) {
      return HandRaiseResult(
        state: _state,
        repCount: _repCount,
        feedback: 'Face the camera so your upper body is visible',
        isTrackingValid: false,
        isTargetReached: false,
        progress: (_repCount / targetReps).clamp(0.0, 1.0),
      );
    }

    // Determine shoulder level reference Y coordinate (higher on screen = smaller Y)
    final shoulderY = (leftShoulder != null && rightShoulder != null)
        ? (leftShoulder.y + rightShoulder.y) / 2
        : (leftShoulder?.y ?? rightShoulder?.y ?? (nose!.y + 80));

    // Reference head level Y (using nose or offset above shoulder)
    final headY = nose != null ? nose.y : (shoulderY - 60);

    // Check if either wrist is raised above head/nose
    final leftRaised = leftWrist != null &&
        leftWrist.likelihood >= _minLandmarkConfidence &&
        leftWrist.y < headY;

    final rightRaised = rightWrist != null &&
        rightWrist.likelihood >= _minLandmarkConfidence &&
        rightWrist.y < headY;

    final isAnyHandRaised = leftRaised || rightRaised;

    // Check if both wrists are lowered below or near shoulder level
    final leftLowered = leftWrist == null ||
        leftWrist.likelihood < _minLandmarkConfidence ||
        leftWrist.y > (shoulderY - 10);

    final rightLowered = rightWrist == null ||
        rightWrist.likelihood < _minLandmarkConfidence ||
        rightWrist.y > (shoulderY - 10);

    final isBothHandsLowered = leftLowered && rightLowered;

    final now = DateTime.now();
    final elapsedMs = now.difference(_lastTransitionTime).inMilliseconds;

    String feedback = '';

    switch (_state) {
      case HandRaiseState.lowered:
        if (isAnyHandRaised && elapsedMs >= _minTransitionMs) {
          _state = HandRaiseState.raised;
          _repCount++;
          _lastTransitionTime = now;
          debugPrint('✋ [HandRaiseCounter] ⬆️ UPWARD RAISE DETECTED! Count incremented: $_repCount / $targetReps (leftY: ${leftWrist?.y.toStringAsFixed(1)}, rightY: ${rightWrist?.y.toStringAsFixed(1)}, headY: ${headY.toStringAsFixed(1)})');

          if (_repCount >= targetReps) {
            feedback = 'Target completed! Great job!';
          } else {
            feedback = 'Raised! Now lower your hand to reset';
          }
        } else {
          feedback = 'Raise your hand above your head';
        }
        break;

      case HandRaiseState.raised:
        // User must bring their hand all the way down below shoulder level before the next rep can be counted
        if (isBothHandsLowered && elapsedMs >= _minTransitionMs) {
          _state = HandRaiseState.lowered;
          _lastTransitionTime = now;
          debugPrint('✋ [HandRaiseCounter] ⬇️ DOWNWARD RESET COMPLETED (Hand returned below shoulder level: ${shoulderY.toStringAsFixed(1)}). Ready for next rep.');
          feedback = 'Good! Raise your hand again';
        } else {
          feedback = 'Lower your hand back down';
        }
        break;
    }

    return HandRaiseResult(
      state: _state,
      repCount: _repCount,
      feedback: feedback,
      isTrackingValid: true,
      isTargetReached: _repCount >= targetReps,
      progress: (_repCount / targetReps).clamp(0.0, 1.0),
    );
  }
}
