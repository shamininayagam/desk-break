import 'package:flutter_test/flutter_test.dart';
import 'package:desk_break/model/workout/engines/squat_counter.dart';
import 'package:desk_break/model/workout/pose_data.dart';
import 'package:desk_break/model/workout/task_journey_state.dart';

SquatPoseFrame _standingFrame({double likelihood = 0.95}) {
  // Vertical line: hip (100, 100), knee (100, 200), ankle (100, 300) -> 180 deg
  return SquatPoseFrame(
    hip: PoseJoint(x: 100, y: 100, likelihood: likelihood),
    knee: PoseJoint(x: 100, y: 200, likelihood: likelihood),
    ankle: PoseJoint(x: 100, y: 300, likelihood: likelihood),
  );
}

SquatPoseFrame _descendingFrame() {
  // ~120 deg knee angle (< 140° descent threshold, > 90° depth threshold)
  return const SquatPoseFrame(
    hip: PoseJoint(x: 0, y: 142, likelihood: 0.95),
    knee: PoseJoint(x: 100, y: 200, likelihood: 0.95),
    ankle: PoseJoint(x: 100, y: 300, likelihood: 0.95),
  );
}

SquatPoseFrame _deepSquatFrame() {
  // 90 deg knee angle: hip (0, 200), knee (100, 200), ankle (100, 300) -> 90 deg
  return const SquatPoseFrame(
    hip: PoseJoint(x: 0, y: 200, likelihood: 0.95),
    knee: PoseJoint(x: 100, y: 200, likelihood: 0.95),
    ankle: PoseJoint(x: 100, y: 300, likelihood: 0.95),
  );
}

void main() {
  group('SquatCounter', () {
    late SquatCounter counter;

    setUp(() {
      counter = SquatCounter(targetReps: 2);
    });

    tearDown(() {
      counter.dispose();
    });

    test('counts full-depth squat reps and reaches success', () {
      counter.processFrame(_standingFrame());
      expect(counter.stateNotifier.value.journey, TaskJourneyState.counting);

      counter.processFrame(_descendingFrame());
      counter.processFrame(_deepSquatFrame());
      counter.processFrame(_standingFrame());
      expect(counter.stateNotifier.value.reps, 1);

      counter.processFrame(_descendingFrame());
      counter.processFrame(_deepSquatFrame());
      counter.processFrame(_standingFrame());
      expect(counter.stateNotifier.value.reps, 2);
      expect(counter.stateNotifier.value.journey, TaskJourneyState.success);
    });

    test('rejects shallow squat without incrementing rep count', () {
      counter.processFrame(_standingFrame());
      counter.processFrame(_descendingFrame());
      counter.processFrame(_standingFrame());

      expect(counter.stateNotifier.value.reps, 0);
      expect(counter.stateNotifier.value.journey, TaskJourneyState.shallow);
    });

    test('freezes progress when outOfFrame', () {
      counter.processFrame(_standingFrame());
      counter.processFrame(_descendingFrame());
      counter.processFrame(_deepSquatFrame());
      counter.processFrame(_standingFrame(likelihood: 0.1));

      expect(counter.stateNotifier.value.journey, TaskJourneyState.outOfFrame);
      expect(counter.stateNotifier.value.reps, 0);

      // Returning upright resumes and completes the in-flight rep
      counter.processFrame(_standingFrame());
      expect(counter.stateNotifier.value.reps, 1);
    });
  });
}
