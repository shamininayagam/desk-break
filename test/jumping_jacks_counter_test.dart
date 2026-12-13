import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:desk_break/model/workout/engines/jumping_jacks_counter.dart';
import 'package:desk_break/model/workout/task_journey_state.dart';

Pose createSyntheticPose({
  required double hipWidth,
  required double ankleDistance,
  required double wristY,
  required double shoulderY,
  required double headY,
  double hipOffsetY = 120.0,
  double? customLeftAnkleX,
  double? customRightAnkleX,
}) {
  const double centerX = 300.0;
  final double leftHipX = centerX - (hipWidth / 2);
  final double rightHipX = centerX + (hipWidth / 2);

  final double leftAnkleX = customLeftAnkleX ?? (centerX - (ankleDistance / 2));
  final double rightAnkleX = customRightAnkleX ?? (centerX + (ankleDistance / 2));

  return Pose(landmarks: {
    PoseLandmarkType.nose: PoseLandmark(
      type: PoseLandmarkType.nose,
      x: centerX,
      y: headY,
      z: 0.0,
      likelihood: 0.95,
    ),
    PoseLandmarkType.leftShoulder: PoseLandmark(
      type: PoseLandmarkType.leftShoulder,
      x: centerX - 50,
      y: shoulderY,
      z: 0.0,
      likelihood: 0.95,
    ),
    PoseLandmarkType.rightShoulder: PoseLandmark(
      type: PoseLandmarkType.rightShoulder,
      x: centerX + 50,
      y: shoulderY,
      z: 0.0,
      likelihood: 0.95,
    ),
    PoseLandmarkType.leftHip: PoseLandmark(
      type: PoseLandmarkType.leftHip,
      x: leftHipX,
      y: shoulderY + hipOffsetY,
      z: 0.0,
      likelihood: 0.95,
    ),
    PoseLandmarkType.rightHip: PoseLandmark(
      type: PoseLandmarkType.rightHip,
      x: rightHipX,
      y: shoulderY + hipOffsetY,
      z: 0.0,
      likelihood: 0.95,
    ),
    PoseLandmarkType.leftWrist: PoseLandmark(
      type: PoseLandmarkType.leftWrist,
      x: centerX - 60,
      y: wristY,
      z: 0.0,
      likelihood: 0.95,
    ),
    PoseLandmarkType.rightWrist: PoseLandmark(
      type: PoseLandmarkType.rightWrist,
      x: centerX + 60,
      y: wristY,
      z: 0.0,
      likelihood: 0.95,
    ),
    PoseLandmarkType.leftAnkle: PoseLandmark(
      type: PoseLandmarkType.leftAnkle,
      x: leftAnkleX,
      y: shoulderY + 280,
      z: 0.0,
      likelihood: 0.95,
    ),
    PoseLandmarkType.rightAnkle: PoseLandmark(
      type: PoseLandmarkType.rightAnkle,
      x: rightAnkleX,
      y: shoulderY + 280,
      z: 0.0,
      likelihood: 0.95,
    ),
  });
}

void main() {
  group('JumpingJacksCounter Biomechanical Kinematics Tests', () {
    late JumpingJacksCounter counter;

    setUp(() {
      counter = JumpingJacksCounter(targetReps: 3);
    });

    tearDown(() {
      counter.dispose();
    });

    test('Initial state is ready with 0 reps and instructions', () {
      expect(counter.reps, equals(0));
      expect(counter.isCompleted, isFalse);
      expect(counter.stateNotifier.value.journey, equals(TaskJourneyState.ready));
      expect(counter.stateNotifier.value.coachMessage, contains('Stand back'));
    });

    test('Arm flapping while standing still (feet together) rejects rep', () {
      // Closed starting position (hipWidth: 60, ankleDist: 50 -> ratio: 0.83, wrist below shoulder)
      final closedPose = createSyntheticPose(
        hipWidth: 60,
        ankleDistance: 50,
        wristY: 300, // below shoulderY: 200
        shoulderY: 200,
        headY: 140,
      );

      // Flap arms overhead, but feet stay together
      final armOnlyPose = createSyntheticPose(
        hipWidth: 60,
        ankleDistance: 50,
        wristY: 100, // above headY: 140
        shoulderY: 200,
        headY: 140,
      );

      counter.processPose(closedPose);
      counter.processPose(armOnlyPose);
      counter.processPose(closedPose);

      expect(counter.reps, equals(0));
    });

    test('Leg jumping without arms overhead rejects rep and flags shallow', () {
      final closedPose = createSyntheticPose(
        hipWidth: 60,
        ankleDistance: 50,
        wristY: 300,
        shoulderY: 200,
        headY: 140,
      );

      // Feet spread wide (130 / 60 = 2.16 ratio), but wrists stay down
      final legOnlyPose = createSyntheticPose(
        hipWidth: 60,
        ankleDistance: 130,
        wristY: 300,
        shoulderY: 200,
        headY: 140,
      );

      counter.processPose(closedPose);
      counter.processPose(legOnlyPose);
      counter.processPose(closedPose);

      expect(counter.reps, equals(0));
      expect(counter.stateNotifier.value.journey, equals(TaskJourneyState.shallow));
    });

    test('One leg stiff and only other leg stepped rejects rep (anti-cheat)', () async {
      final closedPose = createSyntheticPose(
        hipWidth: 60,
        ankleDistance: 50,
        wristY: 300,
        shoulderY: 200,
        headY: 140,
        hipOffsetY: 120,
      );

      // User jumps up (hipOffsetY = 108 -> ~10% jump) BUT right leg stays stiff at center (X=305 vs centerX=300)
      // Left leg steps far to left (X=180 -> 120px away from center)
      final stiffRightLegPose = createSyntheticPose(
        hipWidth: 60,
        ankleDistance: 125, // Total distance is wide!
        wristY: 80, // Arms overhead!
        shoulderY: 200,
        headY: 140,
        hipOffsetY: 108,
        customLeftAnkleX: 180, // moved
        customRightAnkleX: 305, // STIFF at center (only 5px from 300, ratio=5/60=0.08 < 0.65)
      );

      counter.processPose(closedPose);
      await Future.delayed(const Duration(milliseconds: 220));

      counter.processPose(stiffRightLegPose);

      // Repetition should NOT be counted because right leg didn't spread
      expect(counter.reps, equals(0));
      expect(counter.stateNotifier.value.journey, equals(TaskJourneyState.shallow));
      expect(counter.stateNotifier.value.coachMessage, contains('don\'t just step one leg'));
    });

    test('Sliding feet wide without vertical jump impulse rejects rep (anti-cheat)', () async {
      // Baseline standing: hipOffsetY = 120 (torsoHeight = 120)
      final closedPose = createSyntheticPose(
        hipWidth: 60,
        ankleDistance: 50,
        wristY: 300,
        shoulderY: 200,
        headY: 140,
        hipOffsetY: 120,
      );

      // Cheating: feet spread wide and arms overhead, but hips stayed flat on ground (121)
      final slidingCheatPose = createSyntheticPose(
        hipWidth: 60,
        ankleDistance: 130,
        wristY: 80,
        shoulderY: 200,
        headY: 140,
        hipOffsetY: 121, // No upward jump!
      );

      counter.processPose(closedPose);
      await Future.delayed(const Duration(milliseconds: 220));

      counter.processPose(slidingCheatPose);

      // Repetition should NOT be counted because there was no airborne flight phase
      expect(counter.reps, equals(0));
      expect(counter.stateNotifier.value.journey, equals(TaskJourneyState.shallow));
      expect(counter.stateNotifier.value.coachMessage, contains('Don\'t just slide feet'));
    });

    test('Full coordinated jumping jack cycle with vertical flight phase increments rep count', () async {
      // 1. Standing closed baseline: hipOffsetY = 120 (torsoHeight = 120)
      final closedPose = createSyntheticPose(
        hipWidth: 60,
        ankleDistance: 50,
        wristY: 300,
        shoulderY: 200,
        headY: 140,
        hipOffsetY: 120,
      );

      // 2. Mid-air jump phase: hips elevate upward (hipOffsetY shrinks from 120 to 108 -> 10% torso height jump)
      final midAirPose = createSyntheticPose(
        hipWidth: 60,
        ankleDistance: 80,
        wristY: 160,
        shoulderY: 200,
        headY: 140,
        hipOffsetY: 108, // ~12px upward jump (10% of torso height)
      );

      // 3. Wide landing: both feet wide (130 / 60 = 2.16) AND wrists overhead (80 < headY 140)
      final openPose = createSyntheticPose(
        hipWidth: 60,
        ankleDistance: 130,
        wristY: 80,
        shoulderY: 200,
        headY: 140,
        hipOffsetY: 120,
      );

      counter.processPose(closedPose);
      await Future.delayed(const Duration(milliseconds: 50));

      // Execute jump impulse
      counter.processPose(midAirPose);
      await Future.delayed(const Duration(milliseconds: 220));

      // Land in open stance
      counter.processPose(openPose);
      await Future.delayed(const Duration(milliseconds: 220));

      // Return to closed stance
      counter.processPose(closedPose);

      expect(counter.reps, equals(1));
      expect(counter.stateNotifier.value.progress, closeTo(1 / 3, 0.01));
    });

    test('Reaching target repetitions triggers TaskJourneyState.success', () async {
      final closedPose = createSyntheticPose(
        hipWidth: 60,
        ankleDistance: 50,
        wristY: 300,
        shoulderY: 200,
        headY: 140,
        hipOffsetY: 120,
      );

      final midAirPose = createSyntheticPose(
        hipWidth: 60,
        ankleDistance: 80,
        wristY: 160,
        shoulderY: 200,
        headY: 140,
        hipOffsetY: 108,
      );

      final openPose = createSyntheticPose(
        hipWidth: 60,
        ankleDistance: 130,
        wristY: 80,
        shoulderY: 200,
        headY: 140,
        hipOffsetY: 120,
      );

      for (int i = 1; i <= 3; i++) {
        counter.processPose(closedPose);
        await Future.delayed(const Duration(milliseconds: 50));

        counter.processPose(midAirPose);
        await Future.delayed(const Duration(milliseconds: 220));

        counter.processPose(openPose);
        await Future.delayed(const Duration(milliseconds: 220));

        counter.processPose(closedPose);
        expect(counter.reps, equals(i));
      }

      expect(counter.isCompleted, isTrue);
      expect(counter.stateNotifier.value.journey, equals(TaskJourneyState.success));
      expect(counter.stateNotifier.value.coachMessage, contains('Target Reached!'));
    });
  });
}
