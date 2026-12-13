import 'package:flutter/material.dart';
import '../../ui/src/tokens/app_colors.dart';
import 'exercise_type.dart';

/// A single exercise step inside a DeskBreak routine.
class RoutineStep {
  final ExerciseType exercise;
  final int target;

  const RoutineStep({
    required this.exercise,
    required this.target,
  });
}

/// A guided DeskBreak workout session (either a multi-step circuit or a single exercise).
class BreakRoutine {
  final String id;
  final String title;
  final String subtitle;
  final String durationLabel;
  final Color accentColor;
  final IconData icon;
  final List<RoutineStep> steps;

  const BreakRoutine({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.durationLabel,
    required this.accentColor,
    required this.icon,
    required this.steps,
  });

  factory BreakRoutine.single(ExerciseType exercise, {int? target}) {
    return BreakRoutine(
      id: 'single_${exercise.name}',
      title: exercise.displayName,
      subtitle: exercise.description,
      durationLabel: exercise.formatTarget(target ?? exercise.defaultTarget),
      accentColor: exercise.accentColor,
      icon: exercise.icon,
      steps: [
        RoutineStep(
          exercise: exercise,
          target: target ?? exercise.defaultTarget,
        ),
      ],
    );
  }

  static const List<BreakRoutine> presets = [
    BreakRoutine(
      id: 'undo_hunching',
      title: 'Undo 2h of Hunching',
      subtitle: 'Seated-friendly shoulder, neck & posture reset.',
      durationLabel: '~1 min',
      accentColor: AppColors.postureCheck,
      icon: Icons.chair_rounded,
      steps: [
        RoutineStep(exercise: ExerciseType.handRaise, target: 8),
        RoutineStep(exercise: ExerciseType.postureCheck, target: 10),
        RoutineStep(exercise: ExerciseType.tPose, target: 3),
      ],
    ),
    BreakRoutine(
      id: 'slump_reset',
      title: '3 PM Slump Reset',
      subtitle: 'Quick cardio spark between deep-work blocks.',
      durationLabel: '~2 min',
      accentColor: AppColors.jumpingJacks,
      icon: Icons.bolt_rounded,
      steps: [
        RoutineStep(exercise: ExerciseType.jumpingJacks, target: 10),
        RoutineStep(exercise: ExerciseType.dance, target: 15),
      ],
    ),
    BreakRoutine(
      id: 'strength_burst',
      title: 'Full-Body Strength Burst',
      subtitle: 'Quick lower & upper-body compound reps.',
      durationLabel: '~2 min',
      accentColor: AppColors.squats,
      icon: Icons.local_fire_department_rounded,
      steps: [
        RoutineStep(exercise: ExerciseType.squats, target: 5),
        RoutineStep(exercise: ExerciseType.pushUps, target: 4),
      ],
    ),
  ];
}
