import 'break_routine.dart';
import 'exercise_type.dart';

/// Metrics captured for a completed exercise step.
class StepSummary {
  final ExerciseType exercise;
  final int completedCount;
  final int invalidAttempts;

  const StepSummary({
    required this.exercise,
    required this.completedCount,
    required this.invalidAttempts,
  });

  double get formAccuracyPercent {
    if (exercise.isTimeBased) return 100.0;
    final total = completedCount + invalidAttempts;
    if (total == 0) return 100.0;
    return (completedCount / total) * 100.0;
  }
}

/// Aggregated summary emitted when a [BreakRoutine] finishes.
class BreakSessionSummary {
  final BreakRoutine routine;
  final List<StepSummary> steps;
  final Duration elapsed;

  const BreakSessionSummary({
    required this.routine,
    required this.steps,
    required this.elapsed,
  });

  int get totalReps => steps
      .where((s) => !s.exercise.isTimeBased)
      .fold(0, (sum, s) => sum + s.completedCount);

  int get totalInvalidAttempts =>
      steps.fold(0, (sum, s) => sum + s.invalidAttempts);

  double get overallFormAccuracy {
    final repSteps = steps.where((s) => !s.exercise.isTimeBased).toList();
    if (repSteps.isEmpty) return 100.0;
    final valid = repSteps.fold(0, (sum, s) => sum + s.completedCount);
    final invalid = repSteps.fold(0, (sum, s) => sum + s.invalidAttempts);
    final total = valid + invalid;
    if (total == 0) return 100.0;
    return (valid / total) * 100.0;
  }
}
