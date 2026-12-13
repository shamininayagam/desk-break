import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import '../task_journey_state.dart';

/// Immutable landmark snapshot for seated/upright ergonomic posture evaluation.
class PostureCheckFrame {
  final double? leftShoulderX;
  final double? leftShoulderY;
  final double leftShoulderConf;
  final double? rightShoulderX;
  final double? rightShoulderY;
  final double rightShoulderConf;
  final double? earY;
  final double earConf;

  const PostureCheckFrame({
    this.leftShoulderX,
    this.leftShoulderY,
    this.leftShoulderConf = 0.0,
    this.rightShoulderX,
    this.rightShoulderY,
    this.rightShoulderConf = 0.0,
    this.earY,
    this.earConf = 0.0,
  });

  factory PostureCheckFrame.fromPose(Pose pose) {
    final lShoulder = pose.landmarks[PoseLandmarkType.leftShoulder];
    final rShoulder = pose.landmarks[PoseLandmarkType.rightShoulder];
    final lEar = pose.landmarks[PoseLandmarkType.leftEar];
    final rEar = pose.landmarks[PoseLandmarkType.rightEar];

    final validEars = [lEar, rEar]
        .whereType<PoseLandmark>()
        .where((e) => e.likelihood >= 0.4)
        .toList();

    double? earY;
    double earConf = 0.0;
    if (validEars.isNotEmpty) {
      earY =
          validEars.map((e) => e.y).reduce((a, b) => a + b) / validEars.length;
      earConf = validEars
          .map((e) => e.likelihood)
          .reduce((a, b) => math.max(a, b));
    }

    return PostureCheckFrame(
      leftShoulderX: lShoulder?.x,
      leftShoulderY: lShoulder?.y,
      leftShoulderConf: lShoulder?.likelihood ?? 0.0,
      rightShoulderX: rShoulder?.x,
      rightShoulderY: rShoulder?.y,
      rightShoulderConf: rShoulder?.likelihood ?? 0.0,
      earY: earY,
      earConf: earConf,
    );
  }
}

class PostureCheckState {
  final double heldSeconds;
  final double targetSeconds;
  final TaskJourneyState journey;
  final String coachMessage;
  final double earShoulderRatio;
  final double shoulderTiltRatio;

  const PostureCheckState({
    this.heldSeconds = 0.0,
    this.targetSeconds = 10.0,
    this.journey = TaskJourneyState.ready,
    this.coachMessage = 'Sit tall facing the camera with shoulders visible.',
    this.earShoulderRatio = 0.0,
    this.shoulderTiltRatio = 0.0,
  });

  double get progress =>
      targetSeconds <= 0 ? 1.0 : (heldSeconds / targetSeconds).clamp(0.0, 1.0);

  bool get isCompleted => journey == TaskJourneyState.success;
}

/// Evaluates seated/upright ergonomic alignment using ear-to-shoulder vertical
/// separation and shoulder levelness.
class PostureCheckDetector {
  final double targetSeconds;
  final double minEarShoulderRatio;
  final double maxShoulderTiltRatio;

  final ValueNotifier<PostureCheckState> stateNotifier;

  double _heldSeconds = 0.0;
  DateTime? _lastFrameTime;

  PostureCheckDetector({
    this.targetSeconds = 10.0,
    this.minEarShoulderRatio = 0.28,
    this.maxShoulderTiltRatio = 0.14,
  }) : stateNotifier = ValueNotifier(
          PostureCheckState(targetSeconds: targetSeconds),
        );

  void processPose(Pose pose) {
    processFrame(PostureCheckFrame.fromPose(pose));
  }

  /// Processes a single [PostureCheckFrame]. Accepts an optional [dtSeconds]
  /// for deterministic unit testing.
  void processFrame(PostureCheckFrame frame, {double? dtSeconds}) {
    if (_heldSeconds >= targetSeconds) return;

    final now = DateTime.now();
    final dt = dtSeconds ??
        (_lastFrameTime == null
            ? 0.0
            : (now.difference(_lastFrameTime!).inMilliseconds / 1000.0)
                .clamp(0.0, 0.25));
    _lastFrameTime = now;

    final hasShoulders = frame.leftShoulderConf >= 0.5 &&
        frame.rightShoulderConf >= 0.5 &&
        frame.leftShoulderX != null &&
        frame.leftShoulderY != null &&
        frame.rightShoulderX != null &&
        frame.rightShoulderY != null;

    if (!hasShoulders || frame.earY == null || frame.earConf < 0.4) {
      stateNotifier.value = PostureCheckState(
        heldSeconds: _heldSeconds,
        targetSeconds: targetSeconds,
        journey: TaskJourneyState.outOfFrame,
        coachMessage: 'Center your head and shoulders in frame.',
      );
      return;
    }

    final shoulderWidth = math.max(
      (frame.leftShoulderX! - frame.rightShoulderX!).abs(),
      1.0,
    );
    final shoulderMidY = (frame.leftShoulderY! + frame.rightShoulderY!) / 2.0;

    // Positive when ears are above shoulders (screen Y increases downward).
    final earShoulderRatio = (shoulderMidY - frame.earY!) / shoulderWidth;
    final shoulderTiltRatio =
        (frame.leftShoulderY! - frame.rightShoulderY!).abs() / shoulderWidth;

    if (shoulderTiltRatio > maxShoulderTiltRatio) {
      stateNotifier.value = PostureCheckState(
        heldSeconds: _heldSeconds,
        targetSeconds: targetSeconds,
        journey: TaskJourneyState.shallow,
        coachMessage: 'Level your shoulders evenly.',
        earShoulderRatio: earShoulderRatio,
        shoulderTiltRatio: shoulderTiltRatio,
      );
      return;
    }

    if (earShoulderRatio < minEarShoulderRatio) {
      stateNotifier.value = PostureCheckState(
        heldSeconds: _heldSeconds,
        targetSeconds: targetSeconds,
        journey: TaskJourneyState.shallow,
        coachMessage: 'Sit tall & lift your chin—avoid slouching.',
        earShoulderRatio: earShoulderRatio,
        shoulderTiltRatio: shoulderTiltRatio,
      );
      return;
    }

    _heldSeconds = (_heldSeconds + dt).clamp(0.0, targetSeconds);
    final done = _heldSeconds >= targetSeconds;

    stateNotifier.value = PostureCheckState(
      heldSeconds: _heldSeconds,
      targetSeconds: targetSeconds,
      journey: done ? TaskJourneyState.success : TaskJourneyState.counting,
      coachMessage: done
          ? 'Posture Check Complete! Great alignment ✅'
          : 'Great alignment! Hold tall (${(targetSeconds - _heldSeconds).ceil()}s)',
      earShoulderRatio: earShoulderRatio,
      shoulderTiltRatio: shoulderTiltRatio,
    );
  }

  void reset() {
    _heldSeconds = 0.0;
    _lastFrameTime = null;
    stateNotifier.value = PostureCheckState(targetSeconds: targetSeconds);
  }

  void dispose() {
    stateNotifier.dispose();
  }
}
