import 'package:flutter_test/flutter_test.dart';
import 'package:desk_break/model/workout/engines/posture_check_detector.dart';
import 'package:desk_break/model/workout/task_journey_state.dart';

void main() {
  group('PostureCheckDetector', () {
    test('counts aligned seated posture and completes target hold', () {
      final detector = PostureCheckDetector(targetSeconds: 3.0);

      // Shoulders level at y=400, width=200; ears above at y=310 (ratio 0.45 >= 0.28).
      const aligned = PostureCheckFrame(
        leftShoulderX: 300,
        leftShoulderY: 400,
        leftShoulderConf: 0.95,
        rightShoulderX: 500,
        rightShoulderY: 400,
        rightShoulderConf: 0.95,
        earY: 310,
        earConf: 0.95,
      );

      detector.processFrame(aligned, dtSeconds: 1.5);
      expect(detector.stateNotifier.value.journey, TaskJourneyState.counting);
      expect(detector.stateNotifier.value.isCompleted, isFalse);

      detector.processFrame(aligned, dtSeconds: 1.5);
      expect(detector.stateNotifier.value.journey, TaskJourneyState.success);
      expect(detector.stateNotifier.value.isCompleted, isTrue);
      detector.dispose();
    });

    test('flags forward-head slouching and pauses progress', () {
      final detector = PostureCheckDetector(targetSeconds: 3.0);

      // Ears dropped close to shoulders (ratio 0.10 < 0.28).
      const slouched = PostureCheckFrame(
        leftShoulderX: 300,
        leftShoulderY: 400,
        leftShoulderConf: 0.95,
        rightShoulderX: 500,
        rightShoulderY: 400,
        rightShoulderConf: 0.95,
        earY: 380,
        earConf: 0.95,
      );

      detector.processFrame(slouched, dtSeconds: 2.0);
      expect(detector.stateNotifier.value.journey, TaskJourneyState.shallow);
      expect(detector.stateNotifier.value.heldSeconds, 0.0);
      expect(
        detector.stateNotifier.value.coachMessage,
        contains('avoid slouching'),
      );
      detector.dispose();
    });

    test('flags uneven shoulder tilt', () {
      final detector = PostureCheckDetector(targetSeconds: 3.0);

      // Shoulder tilt = 60 / 200 = 0.30 > 0.14.
      const tilted = PostureCheckFrame(
        leftShoulderX: 300,
        leftShoulderY: 370,
        leftShoulderConf: 0.95,
        rightShoulderX: 500,
        rightShoulderY: 430,
        rightShoulderConf: 0.95,
        earY: 300,
        earConf: 0.95,
      );

      detector.processFrame(tilted, dtSeconds: 1.0);
      expect(detector.stateNotifier.value.journey, TaskJourneyState.shallow);
      expect(
        detector.stateNotifier.value.coachMessage,
        contains('Level your shoulders'),
      );
      detector.dispose();
    });
  });
}
