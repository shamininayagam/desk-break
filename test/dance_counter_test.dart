import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:desk_break/model/workout/engines/dance_counter.dart';

Pose _createPose({
  required double noseY,
  required double shoulderY,
  required double hipY,
  required double kneeY,
  double shoulderX = 100,
  double hipX = 100,
  double wristX = 100,
  double wristY = 200,
  double kneeX = 100,
  double likelihood = 0.95,
}) {
  return Pose(
    landmarks: {
      PoseLandmarkType.nose: PoseLandmark(
        type: PoseLandmarkType.nose,
        x: shoulderX,
        y: noseY,
        z: 0,
        likelihood: likelihood,
      ),
      PoseLandmarkType.leftShoulder: PoseLandmark(
        type: PoseLandmarkType.leftShoulder,
        x: shoulderX - 20,
        y: shoulderY,
        z: 0,
        likelihood: likelihood,
      ),
      PoseLandmarkType.rightShoulder: PoseLandmark(
        type: PoseLandmarkType.rightShoulder,
        x: shoulderX + 20,
        y: shoulderY,
        z: 0,
        likelihood: likelihood,
      ),
      PoseLandmarkType.leftWrist: PoseLandmark(
        type: PoseLandmarkType.leftWrist,
        x: wristX,
        y: wristY,
        z: 0,
        likelihood: likelihood,
      ),
      PoseLandmarkType.leftHip: PoseLandmark(
        type: PoseLandmarkType.leftHip,
        x: hipX - 10,
        y: hipY,
        z: 0,
        likelihood: likelihood,
      ),
      PoseLandmarkType.rightHip: PoseLandmark(
        type: PoseLandmarkType.rightHip,
        x: hipX + 10,
        y: hipY,
        z: 0,
        likelihood: likelihood,
      ),
      PoseLandmarkType.leftKnee: PoseLandmark(
        type: PoseLandmarkType.leftKnee,
        x: kneeX,
        y: kneeY,
        z: 0,
        likelihood: likelihood,
      ),
      PoseLandmarkType.rightKnee: PoseLandmark(
        type: PoseLandmarkType.rightKnee,
        x: kneeX + 20,
        y: kneeY,
        z: 0,
        likelihood: likelihood,
      ),
    },
  );
}

void main() {
  group('DanceCounter Body-Relative Tests', () {
    late DanceCounter counter;

    setUp(() {
      counter = DanceCounter(targetSeconds: 15.0);
    });

    tearDown(() {
      counter.dispose();
    });

    test('Initial state requires 15 seconds and guides user to step back', () {
      expect(counter.secondsRemaining, equals(15.0));
      expect(counter.isCompleted, isFalse);
      expect(counter.stateNotifier.value.isStanding, isFalse);
      expect(counter.stateNotifier.value.isDancing, isFalse);
      expect(counter.stateNotifier.value.coachMessage, contains('Step back'));
    });

    test('Lying down in bed rejects standing gate', () {
      final bedPose = _createPose(
        noseY: 300,
        shoulderY: 280,
        hipY: 310,
        kneeY: 305,
      );

      counter.processPose(bedPose);

      expect(counter.stateNotifier.value.isStanding, isFalse);
      expect(counter.stateNotifier.value.isDancing, isFalse);
      expect(counter.secondsRemaining, equals(15.0));
    });

    test('Standing still (statue) FREEZES the countdown timer', () {
      // Standard standing pose: torso height = 250 - 120 = 130px
      final standingPose = _createPose(
        noseY: 50,
        shoulderY: 120,
        hipY: 250,
        kneeY: 400,
        wristX: 100,
        wristY: 180,
        kneeX: 100,
      );

      counter.processPose(standingPose);
      counter.processPose(standingPose);

      expect(counter.stateNotifier.value.isStanding, isTrue);
      expect(counter.stateNotifier.value.isDancing, isFalse);
      expect(counter.secondsRemaining, equals(15.0));
      expect(counter.stateNotifier.value.coachMessage, contains('Don\'t stand still'));
    });

    test('Moving only the phone (camera shake) results in ZERO progress', () async {
      // Simulating the user holding or shaking the phone:
      // The entire body shifts by +80px in X and +50px in Y in the camera image,
      // but relative distance between limbs and torso is 100% UNCHANGED.
      final frame1 = _createPose(
        noseY: 50,
        shoulderY: 120,
        hipY: 250,
        kneeY: 400,
        shoulderX: 100,
        hipX: 100,
        wristX: 100,
        wristY: 180,
        kneeX: 100,
      );

      counter.processPose(frame1);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      // Camera shifted right by 80px and down by 50px
      final cameraMovedFrame2 = _createPose(
        noseY: 50 + 50,
        shoulderY: 120 + 50,
        hipY: 250 + 50,
        kneeY: 400 + 50,
        shoulderX: 100 + 80,
        hipX: 100 + 80,
        wristX: 100 + 80,
        wristY: 180 + 50,
        kneeX: 100 + 80,
      );

      counter.processPose(cameraMovedFrame2);

      // Shaking the phone should NOT trick the counter into dancing!
      expect(counter.stateNotifier.value.isDancing, isFalse);
      expect(counter.secondsRemaining, equals(15.0));
    });

    test('Authentic dancing (arms moving relative to torso + stepping) advances timer', () async {
      final initialStanding = _createPose(
        noseY: 50,
        shoulderY: 120,
        hipY: 250,
        kneeY: 400,
        shoulderX: 100,
        hipX: 100,
        wristX: 100,
        wristY: 180,
        kneeX: 100,
      );

      counter.processPose(initialStanding);
      await Future<void>.delayed(const Duration(milliseconds: 60));

      // User swings hand overhead and steps sideways:
      // Torso height is 130px.
      // Hand moves from (100, 180) to (180, 80) -> relative displacement > 0.6 (> 0.12)
      // Leg steps from kneeX 100 to 130 -> step delta = 30 / 130 = 0.23 (> 0.08)
      final danceFrame = _createPose(
        noseY: 50,
        shoulderY: 120,
        hipY: 250,
        kneeY: 400,
        shoulderX: 100,
        hipX: 100,
        wristX: 180,
        wristY: 80,
        kneeX: 130,
      );

      counter.processPose(danceFrame);

      expect(counter.stateNotifier.value.isStanding, isTrue);
      expect(counter.stateNotifier.value.isDancing, isTrue);
      expect(counter.secondsRemaining, lessThan(15.0));
      expect(counter.stateNotifier.value.coachMessage, contains('Keep grooving'));
    });
  });
}
