import 'package:flutter_test/flutter_test.dart';
import 'package:desk_break/model/workout/engines/push_up_counter.dart';
import 'package:desk_break/model/workout/pose_data.dart';
import 'package:desk_break/model/workout/task_journey_state.dart';

void main() {
  group('PushUpCounter Biomechanics & Kinematics Tests', () {
    late PushUpCounter counter;

    setUp(() {
      counter = PushUpCounter(targetReps: 4);
    });

    tearDown(() {
      counter.dispose();
    });

    test('Initial state is ready with 0 reps', () {
      expect(counter.stateNotifier.value.journey, equals(TaskJourneyState.ready));
      expect(counter.stateNotifier.value.reps, equals(0));
    });

    test('Rejects upright sitting/standing forward bend (torso not horizontal)', () {
      const uprightFrame = PushUpPoseFrame(
        shoulder: PoseJoint(x: 200, y: 100, likelihood: 0.9),
        elbow: PoseJoint(x: 200, y: 200, likelihood: 0.9),
        wrist: PoseJoint(x: 200, y: 300, likelihood: 0.9),
        hip: PoseJoint(x: 180, y: 400, likelihood: 0.9),
        knee: PoseJoint(x: 180, y: 600, likelihood: 0.9),
      );

      counter.processFrame(uprightFrame);

      expect(counter.stateNotifier.value.isTorsoHorizontal, isFalse);
      expect(counter.stateNotifier.value.coachMessage, contains('Lie down in horizontal plank'));
      expect(counter.stateNotifier.value.reps, equals(0));
    });

    test('Rejects waist bending / downward dog (hip angle < 130°)', () {
      const hipBentFrame = PushUpPoseFrame(
        shoulder: PoseJoint(x: 100, y: 300, likelihood: 0.9),
        elbow: PoseJoint(x: 100, y: 350, likelihood: 0.9),
        wrist: PoseJoint(x: 100, y: 400, likelihood: 0.9),
        hip: PoseJoint(x: 300, y: 200, likelihood: 0.9),
        knee: PoseJoint(x: 450, y: 350, likelihood: 0.9),
      );

      counter.processFrame(hipBentFrame);

      expect(counter.stateNotifier.value.isPlankRigid, isFalse);
      expect(counter.stateNotifier.value.coachMessage, contains('Do not bend at the hips'));
      expect(counter.stateNotifier.value.reps, equals(0));
    });

    test('Proper horizontal push-up full rep increments counter', () {
      const plankFrame = PushUpPoseFrame(
        shoulder: PoseJoint(x: 200, y: 300, likelihood: 0.9),
        elbow: PoseJoint(x: 200, y: 380, likelihood: 0.9),
        wrist: PoseJoint(x: 200, y: 460, likelihood: 0.9),
        hip: PoseJoint(x: 450, y: 320, likelihood: 0.9),
        knee: PoseJoint(x: 650, y: 330, likelihood: 0.9),
      );

      const bottomFrame = PushUpPoseFrame(
        shoulder: PoseJoint(x: 200, y: 400, likelihood: 0.9),
        elbow: PoseJoint(x: 150, y: 460, likelihood: 0.9),
        wrist: PoseJoint(x: 200, y: 460, likelihood: 0.9),
        hip: PoseJoint(x: 450, y: 420, likelihood: 0.9),
        knee: PoseJoint(x: 650, y: 430, likelihood: 0.9),
      );

      counter.processFrame(plankFrame);
      expect(counter.stateNotifier.value.isTorsoHorizontal, isTrue);
      expect(counter.stateNotifier.value.reps, equals(0));

      counter.processFrame(bottomFrame);
      expect(counter.stateNotifier.value.currentElbowAngle, lessThanOrEqualTo(90.0));
      expect(counter.stateNotifier.value.reps, equals(0));

      counter.processFrame(plankFrame);
      expect(counter.stateNotifier.value.reps, equals(1));
      expect(counter.stateNotifier.value.coachMessage, contains('Good rep!'));
    });

    test('Shallow push-up emits warning and does not increment reps', () {
      const plankFrame = PushUpPoseFrame(
        shoulder: PoseJoint(x: 200, y: 300, likelihood: 0.9),
        elbow: PoseJoint(x: 200, y: 380, likelihood: 0.9),
        wrist: PoseJoint(x: 200, y: 460, likelihood: 0.9),
        hip: PoseJoint(x: 450, y: 320, likelihood: 0.9),
        knee: PoseJoint(x: 650, y: 330, likelihood: 0.9),
      );

      const shallowFrame = PushUpPoseFrame(
        shoulder: PoseJoint(x: 200, y: 340, likelihood: 0.9),
        elbow: PoseJoint(x: 170, y: 420, likelihood: 0.9),
        wrist: PoseJoint(x: 200, y: 460, likelihood: 0.9),
        hip: PoseJoint(x: 450, y: 360, likelihood: 0.9),
        knee: PoseJoint(x: 650, y: 370, likelihood: 0.9),
      );

      counter.processFrame(plankFrame);
      counter.processFrame(shallowFrame);
      counter.processFrame(plankFrame);

      expect(counter.stateNotifier.value.journey, equals(TaskJourneyState.shallow));
      expect(counter.stateNotifier.value.coachMessage, contains('Lower your chest deeper'));
      expect(counter.stateNotifier.value.reps, equals(0));
    });

    test('Completing 4 authentic reps triggers TaskJourneyState.success', () {
      const plankFrame = PushUpPoseFrame(
        shoulder: PoseJoint(x: 200, y: 300, likelihood: 0.9),
        elbow: PoseJoint(x: 200, y: 380, likelihood: 0.9),
        wrist: PoseJoint(x: 200, y: 460, likelihood: 0.9),
        hip: PoseJoint(x: 450, y: 320, likelihood: 0.9),
        knee: PoseJoint(x: 650, y: 330, likelihood: 0.9),
      );

      const bottomFrame = PushUpPoseFrame(
        shoulder: PoseJoint(x: 200, y: 400, likelihood: 0.9),
        elbow: PoseJoint(x: 150, y: 460, likelihood: 0.9),
        wrist: PoseJoint(x: 200, y: 460, likelihood: 0.9),
        hip: PoseJoint(x: 450, y: 420, likelihood: 0.9),
        knee: PoseJoint(x: 650, y: 430, likelihood: 0.9),
      );

      for (int i = 1; i <= 4; i++) {
        counter.processFrame(plankFrame);
        counter.processFrame(bottomFrame);
        counter.processFrame(plankFrame);
        expect(counter.stateNotifier.value.reps, equals(i));
      }

      expect(counter.stateNotifier.value.journey, equals(TaskJourneyState.success));
      expect(counter.stateNotifier.value.coachMessage, contains('4 / 4 Done! Great Work'));
    });
  });
}
