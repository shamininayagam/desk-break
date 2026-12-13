import 'dart:async';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import '../engines/dance_counter.dart';
import '../engines/hand_raise_counter.dart';
import '../engines/jumping_jacks_counter.dart';
import '../engines/posture_check_detector.dart';
import '../engines/push_up_counter.dart';
import '../engines/squat_counter.dart';
import '../engines/t_pose_detector.dart';
import '../exercise_type.dart';
import '../pose_data.dart';
import '../task_journey_state.dart';

/// Unified frame-level telemetry emitted by any [WorkoutTaskDetector].
class WorkoutFrameUpdate {
  final int currentCount;
  final int targetCount;
  final double progress;
  final TaskJourneyState journey;
  final String coachMessage;
  final bool isCompleted;
  final String? diagnosticLabel;

  const WorkoutFrameUpdate({
    required this.currentCount,
    required this.targetCount,
    required this.progress,
    required this.journey,
    required this.coachMessage,
    required this.isCompleted,
    this.diagnosticLabel,
  });

  bool get isOutOfFrame => journey == TaskJourneyState.outOfFrame;
  bool get isShallow => journey == TaskJourneyState.shallow;
}

/// Abstract detector contract modeled after `pogo_alarm`'s `WorkoutTaskDetector`.
///
/// Wraps each exercise engine behind a single reactive [updates] stream so
/// [WorkoutTaskController] and the UI remain completely decoupled from individual
/// exercise state machine implementations.
abstract class WorkoutTaskDetector {
  WorkoutTaskDetector();

  final StreamController<WorkoutFrameUpdate> _updateController =
      StreamController<WorkoutFrameUpdate>.broadcast();

  Stream<WorkoutFrameUpdate> get updates => _updateController.stream;

  void emitUpdate(WorkoutFrameUpdate update) {
    if (!_updateController.isClosed) {
      _updateController.add(update);
    }
  }

  void onPoseDetected(Pose pose);

  void reset();

  void dispose() {
    _updateController.close();
  }

  /// Factory creating the appropriate [WorkoutTaskDetector] for [exercise].
  factory WorkoutTaskDetector.forExercise(
    ExerciseType exercise, {
    required int target,
  }) {
    return switch (exercise) {
      ExerciseType.squats => _SquatDetectorAdapter(targetReps: target),
      ExerciseType.pushUps => _PushUpDetectorAdapter(targetReps: target),
      ExerciseType.jumpingJacks =>
        _JumpingJacksDetectorAdapter(targetReps: target),
      ExerciseType.handRaise => _HandRaiseDetectorAdapter(targetReps: target),
      ExerciseType.postureCheck =>
        _PostureCheckDetectorAdapter(targetSeconds: target),
      ExerciseType.tPose => _TPoseDetectorAdapter(targetSeconds: target),
      ExerciseType.dance => _DanceDetectorAdapter(targetSeconds: target),
    };
  }
}

class _SquatDetectorAdapter extends WorkoutTaskDetector {
  final SquatCounter _counter;
  final int targetReps;

  _SquatDetectorAdapter({required this.targetReps})
      : _counter = SquatCounter(targetReps: targetReps) {
    _counter.stateNotifier.addListener(_onStateChanged);
  }

  void _onStateChanged() {
    final s = _counter.stateNotifier.value;
    emitUpdate(WorkoutFrameUpdate(
      currentCount: s.reps,
      targetCount: targetReps,
      progress: (s.reps / targetReps).clamp(0.0, 1.0),
      journey: s.journey,
      coachMessage: s.coachMessage,
      isCompleted: s.journey == TaskJourneyState.success,
      diagnosticLabel: 'Knee: ${s.currentKneeAngle.toStringAsFixed(0)}°',
    ));
  }

  @override
  void onPoseDetected(Pose pose) {
    _counter.processFrame(SquatPoseFrame.fromPose(pose));
  }

  @override
  void reset() => _counter.reset();

  @override
  void dispose() {
    _counter.stateNotifier.removeListener(_onStateChanged);
    _counter.dispose();
    super.dispose();
  }
}

class _PushUpDetectorAdapter extends WorkoutTaskDetector {
  final PushUpCounter _counter;
  final int targetReps;

  _PushUpDetectorAdapter({required this.targetReps})
      : _counter = PushUpCounter(targetReps: targetReps) {
    _counter.stateNotifier.addListener(_onStateChanged);
  }

  void _onStateChanged() {
    final s = _counter.stateNotifier.value;
    emitUpdate(WorkoutFrameUpdate(
      currentCount: s.reps,
      targetCount: targetReps,
      progress: (s.reps / targetReps).clamp(0.0, 1.0),
      journey: s.journey,
      coachMessage: s.coachMessage,
      isCompleted: s.journey == TaskJourneyState.success,
      diagnosticLabel: 'Elbow: ${s.currentElbowAngle.toStringAsFixed(0)}°',
    ));
  }

  @override
  void onPoseDetected(Pose pose) {
    _counter.processFrame(PushUpPoseFrame.fromPose(pose));
  }

  @override
  void reset() => _counter.reset();

  @override
  void dispose() {
    _counter.stateNotifier.removeListener(_onStateChanged);
    _counter.dispose();
    super.dispose();
  }
}

class _JumpingJacksDetectorAdapter extends WorkoutTaskDetector {
  final JumpingJacksCounter _counter;
  final int targetReps;

  _JumpingJacksDetectorAdapter({required this.targetReps})
      : _counter = JumpingJacksCounter(targetReps: targetReps) {
    _counter.stateNotifier.addListener(_onStateChanged);
  }

  void _onStateChanged() {
    final s = _counter.stateNotifier.value;
    emitUpdate(WorkoutFrameUpdate(
      currentCount: s.reps,
      targetCount: targetReps,
      progress: s.progress,
      journey: s.journey,
      coachMessage: s.coachMessage,
      isCompleted: s.journey == TaskJourneyState.success,
      diagnosticLabel: 'Spread: ${s.feetSpreadRatio.toStringAsFixed(1)}x',
    ));
  }

  @override
  void onPoseDetected(Pose pose) {
    _counter.processPose(pose);
  }

  @override
  void reset() => _counter.reset();

  @override
  void dispose() {
    _counter.stateNotifier.removeListener(_onStateChanged);
    _counter.dispose();
    super.dispose();
  }
}

class _HandRaiseDetectorAdapter extends WorkoutTaskDetector {
  final HandRaiseCounter _counter;
  final int targetReps;

  _HandRaiseDetectorAdapter({required this.targetReps})
      : _counter = HandRaiseCounter(targetReps: targetReps);

  @override
  void onPoseDetected(Pose pose) {
    final r = _counter.processPose(pose);
    emitUpdate(WorkoutFrameUpdate(
      currentCount: r.repCount,
      targetCount: targetReps,
      progress: r.progress,
      journey: r.isTargetReached
          ? TaskJourneyState.success
          : (r.isTrackingValid
              ? TaskJourneyState.counting
              : TaskJourneyState.outOfFrame),
      coachMessage: r.feedback,
      isCompleted: r.isTargetReached,
    ));
  }

  @override
  void reset() => _counter.reset();
}

class _TPoseDetectorAdapter extends WorkoutTaskDetector {
  final TPoseHoldTracker _tracker;
  final int targetSeconds;

  _TPoseDetectorAdapter({required this.targetSeconds})
      : _tracker = TPoseHoldTracker(requiredHoldMs: targetSeconds * 1000) {
    _tracker.progress.addListener(_onStateChanged);
    _tracker.confirmed.addListener(_onStateChanged);
  }

  void _onStateChanged() {
    final p = _tracker.progress.value;
    final done = _tracker.confirmed.value;
    emitUpdate(WorkoutFrameUpdate(
      currentCount: (p * targetSeconds).round(),
      targetCount: targetSeconds,
      progress: p,
      journey: done ? TaskJourneyState.success : TaskJourneyState.counting,
      coachMessage: _tracker.lastReason.value,
      isCompleted: done,
      diagnosticLabel: '${(p * targetSeconds).toStringAsFixed(1)}s / ${targetSeconds}s',
    ));
  }

  @override
  void onPoseDetected(Pose pose) {
    _tracker.onFrame(pose);
  }

  @override
  void reset() => _tracker.reset();

  @override
  void dispose() {
    _tracker.progress.removeListener(_onStateChanged);
    _tracker.confirmed.removeListener(_onStateChanged);
    _tracker.dispose();
    super.dispose();
  }
}

class _DanceDetectorAdapter extends WorkoutTaskDetector {
  final DanceCounter _counter;
  final int targetSeconds;

  _DanceDetectorAdapter({required this.targetSeconds})
      : _counter = DanceCounter(targetSeconds: targetSeconds.toDouble()) {
    _counter.stateNotifier.addListener(_onStateChanged);
  }

  void _onStateChanged() {
    final s = _counter.stateNotifier.value;
    final elapsed = (targetSeconds - s.secondsRemaining).ceil().clamp(0, targetSeconds);
    emitUpdate(WorkoutFrameUpdate(
      currentCount: elapsed,
      targetCount: targetSeconds,
      progress: s.progress,
      journey: s.isCompleted
          ? TaskJourneyState.success
          : (s.isStanding
              ? TaskJourneyState.counting
              : TaskJourneyState.outOfFrame),
      coachMessage: s.coachMessage,
      isCompleted: s.isCompleted,
      diagnosticLabel: '${s.secondsRemaining.toStringAsFixed(0)}s left',
    ));
  }

  @override
  void onPoseDetected(Pose pose) {
    _counter.processPose(pose);
  }

  @override
  void reset() => _counter.reset();

  @override
  void dispose() {
    _counter.stateNotifier.removeListener(_onStateChanged);
    _counter.dispose();
    super.dispose();
  }
}

class _PostureCheckDetectorAdapter extends WorkoutTaskDetector {
  final PostureCheckDetector _detector;
  final int targetSeconds;

  _PostureCheckDetectorAdapter({required this.targetSeconds})
      : _detector =
            PostureCheckDetector(targetSeconds: targetSeconds.toDouble()) {
    _detector.stateNotifier.addListener(_onStateChanged);
  }

  void _onStateChanged() {
    final s = _detector.stateNotifier.value;
    emitUpdate(WorkoutFrameUpdate(
      currentCount: s.heldSeconds.floor(),
      targetCount: targetSeconds,
      progress: s.progress,
      journey: s.journey,
      coachMessage: s.coachMessage,
      isCompleted: s.isCompleted,
      diagnosticLabel:
          '${s.heldSeconds.toStringAsFixed(1)}s / ${targetSeconds}s',
    ));
  }

  @override
  void onPoseDetected(Pose pose) => _detector.processPose(pose);

  @override
  void reset() => _detector.reset();

  @override
  void dispose() {
    _detector.stateNotifier.removeListener(_onStateChanged);
    _detector.dispose();
    super.dispose();
  }
}
