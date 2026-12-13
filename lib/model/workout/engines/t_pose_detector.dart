import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

/// Diagnostic evaluation result of a single frame for T-pose geometry.
class TPoseResult {
  /// Whether the frame satisfies all geometric requirements of a T-pose.
  final bool isTPose;

  /// The minimum landmark confidence among the participating joints [0.0, 1.0].
  final double confidence;

  /// Human-readable explanation of why the pose succeeded or failed.
  /// Shown directly in the on-device diagnostic UI for live debugging.
  final String reason;

  const TPoseResult({
    required this.isTPose,
    required this.confidence,
    required this.reason,
  });
}

/// Evaluates whether a body pose conforms to a T-pose geometry.
///
/// Implements the stateless geometry smoke-test specified in `FLUTTER_POSE_DETECTION_POC.md` §7a:
/// - Verifies the complete camera -> InputImage -> ML Kit pipeline without complex rep state.
/// - Checks 6 upper body landmarks (shoulders, elbows, wrists).
/// - Enforces:
///   1. Landmark confidence >= 0.5.
///   2. Both arms straight (shoulder-elbow-wrist 3-point angle >= 155°).
///   3. Both arms level with shoulders (elbow/wrist Y within body-relative shoulder tolerance).
///   4. Wrists extended outward away from shoulders (prevents hands on hips).
class TPoseDetector {
  static const double _minLikelihood = 0.5;
  static const double _straightArmMinAngle = 155.0;

  /// Evaluates a detected [Pose] against T-pose geometric constraints.
  TPoseResult evaluate(Pose pose) {
    final ls = pose.landmarks[PoseLandmarkType.leftShoulder];
    final rs = pose.landmarks[PoseLandmarkType.rightShoulder];
    final le = pose.landmarks[PoseLandmarkType.leftElbow];
    final re = pose.landmarks[PoseLandmarkType.rightElbow];
    final lw = pose.landmarks[PoseLandmarkType.leftWrist];
    final rw = pose.landmarks[PoseLandmarkType.rightWrist];

    // 1. Verify all 6 key upper body landmarks exist
    if (ls == null || rs == null || le == null || re == null || lw == null || rw == null) {
      return const TPoseResult(
        isTPose: false,
        confidence: 0.0,
        reason: 'Step back: Upper body landmarks not fully visible',
      );
    }

    // 2. Enforce minimum confidence threshold across all 6 joints
    final minConf = [
      ls.likelihood,
      rs.likelihood,
      le.likelihood,
      re.likelihood,
      lw.likelihood,
      rw.likelihood,
    ].reduce(math.min);

    if (minConf < _minLikelihood) {
      return TPoseResult(
        isTPose: false,
        confidence: minConf,
        reason: 'Low landmark confidence (${(minConf * 100).toStringAsFixed(0)}%) - ensure good lighting',
      );
    }

    // 3. Both arms straight: shoulder-elbow-wrist angle >= 155°
    final leftArmAngle = _calculateAngle(
      aX: ls.x, aY: ls.y,
      bX: le.x, bY: le.y,
      cX: lw.x, cY: lw.y,
    );
    final rightArmAngle = _calculateAngle(
      aX: rs.x, aY: rs.y,
      bX: re.x, bY: re.y,
      cX: rw.x, cY: rw.y,
    );

    if (leftArmAngle < _straightArmMinAngle || rightArmAngle < _straightArmMinAngle) {
      return TPoseResult(
        isTPose: false,
        confidence: minConf,
        reason: 'Straighten your arms (L: ${leftArmAngle.toStringAsFixed(0)}°, R: ${rightArmAngle.toStringAsFixed(0)}°)',
      );
    }

    // 4. Both arms level with shoulders using body-relative tolerance
    // Distance between shoulders gives scale invariance regardless of camera distance
    final shoulderWidth = math.sqrt(
      math.pow(ls.x - rs.x, 2) + math.pow(ls.y - rs.y, 2),
    );
    final levelTolerance = shoulderWidth * 0.35;

    final leftElbowYDiff = (le.y - ls.y).abs();
    final leftWristYDiff = (lw.y - ls.y).abs();
    final rightElbowYDiff = (re.y - rs.y).abs();
    final rightWristYDiff = (rw.y - rs.y).abs();

    if (leftElbowYDiff > levelTolerance ||
        leftWristYDiff > levelTolerance ||
        rightElbowYDiff > levelTolerance ||
        rightWristYDiff > levelTolerance) {
      return TPoseResult(
        isTPose: false,
        confidence: minConf,
        reason: 'Raise or lower arms to shoulder level',
      );
    }

    // 5. Wrists extended away from shoulder (ensures arms are outstretched)
    final leftArmSpan = math.sqrt(math.pow(lw.x - ls.x, 2) + math.pow(lw.y - ls.y, 2));
    final rightArmSpan = math.sqrt(math.pow(rw.x - rs.x, 2) + math.pow(rw.y - rs.y, 2));
    if (leftArmSpan < shoulderWidth * 0.6 || rightArmSpan < shoulderWidth * 0.6) {
      return TPoseResult(
        isTPose: false,
        confidence: minConf,
        reason: 'Extend wrists straight out to each side',
      );
    }

    return TPoseResult(
      isTPose: true,
      confidence: minConf,
      reason: 'T-pose detected! Hold steady.',
    );
  }

  /// Calculates the 3-point angle ABC at vertex B in degrees via vector dot-product.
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

    if (mag1 == 0 || mag2 == 0) return 0.0;
    final cosVal = (dot / (mag1 * mag2)).clamp(-1.0, 1.0);
    return math.acos(cosVal) * (180.0 / math.pi);
  }
}

/// Enforces an ~800ms sustained hold before confirming the T-pose.
///
/// Implements the honesty principle: "a result must be sustained, not just glimpsed".
/// Prevents transient detection anomalies or lucky single frames from falsely confirming the test.
class TPoseHoldTracker {
  final TPoseDetector detector = TPoseDetector();

  /// Duration in milliseconds the T-pose must be continuously held.
  final int requiredHoldMs;

  TPoseHoldTracker({this.requiredHoldMs = 3000});

  DateTime? _holdStartTime;

  /// Progress of the current hold in the range [0.0, 1.0].
  final ValueNotifier<double> progress = ValueNotifier<double>(0.0);

  /// True once the T-pose has been held continuously for [requiredHoldMs].
  final ValueNotifier<bool> confirmed = ValueNotifier<bool>(false);

  /// Live diagnostic reason string.
  final ValueNotifier<String> lastReason = ValueNotifier<String>('Position yourself in a T-pose');

  /// Evaluates an incoming camera frame and updates hold timer progress.
  void onFrame(Pose pose) {
    if (confirmed.value) return;

    final result = detector.evaluate(pose);
    lastReason.value = result.reason;

    final now = DateTime.now();
    if (result.isTPose) {
      _holdStartTime ??= now;
      final elapsedMs = now.difference(_holdStartTime!).inMilliseconds;
      final currentProgress = (elapsedMs / requiredHoldMs).clamp(0.0, 1.0);
      progress.value = currentProgress;

      if (currentProgress >= 1.0) {
        confirmed.value = true;
        lastReason.value = 'T-pose Stretch Complete!';
      }
    } else {
      // Reset hold progress if the user drops the pose before completion
      _holdStartTime = null;
      progress.value = 0.0;
    }
  }

  /// Resets the hold tracker state to re-run the smoke test.
  void reset() {
    _holdStartTime = null;
    progress.value = 0.0;
    confirmed.value = false;
    lastReason.value = 'Position yourself in a T-pose';
  }

  void dispose() {
    progress.dispose();
    confirmed.dispose();
    lastReason.dispose();
  }
}
