import 'package:flutter/material.dart';
import '../../ui/src/tokens/app_colors.dart';

/// Supported pose-detection exercises in DeskBreak.
enum ExerciseType {
  handRaise,
  postureCheck,
  tPose,
  squats,
  jumpingJacks,
  pushUps,
  dance,
}

extension ExerciseTypeX on ExerciseType {
  String get displayName => switch (this) {
        ExerciseType.handRaise => 'Hand Raises',
        ExerciseType.postureCheck => 'Posture Check',
        ExerciseType.tPose => 'T-Pose Stretch',
        ExerciseType.squats => 'Squats',
        ExerciseType.jumpingJacks => 'Jumping Jacks',
        ExerciseType.pushUps => 'Push-Ups',
        ExerciseType.dance => 'Kinetic Dance',
      };

  String get postureLabel => switch (this) {
        ExerciseType.handRaise => 'Desk / Seated',
        ExerciseType.postureCheck => 'Seated',
        ExerciseType.tPose => 'Upper Body',
        ExerciseType.squats => 'Standing',
        ExerciseType.jumpingJacks => 'Full Body',
        ExerciseType.pushUps => 'Floor',
        ExerciseType.dance => 'Cardio',
      };

  String get description => switch (this) {
        ExerciseType.handRaise =>
          'Raise your hand overhead and lower to shoulder level.',
        ExerciseType.postureCheck =>
          'Sit tall with level shoulders and ears aligned over shoulders.',
        ExerciseType.tPose =>
          'Extend both arms straight out at shoulder height and hold.',
        ExerciseType.squats =>
          'Lower hips below 100° knee angle and return upright.',
        ExerciseType.jumpingJacks =>
          'Jump feet wide while clapping hands overhead.',
        ExerciseType.pushUps =>
          'Keep a rigid plank and lower chest to <=90° elbow angle.',
        ExerciseType.dance =>
          'Move continuously! Body-relative tracking ignores phone shake.',
      };

  int get defaultTarget => switch (this) {
        ExerciseType.handRaise => 8,
        ExerciseType.postureCheck => 10, // seconds
        ExerciseType.tPose => 3, // seconds
        ExerciseType.squats => 5,
        ExerciseType.jumpingJacks => 10,
        ExerciseType.pushUps => 4,
        ExerciseType.dance => 15, // seconds
      };

  bool get isTimeBased =>
      this == ExerciseType.postureCheck ||
      this == ExerciseType.tPose ||
      this == ExerciseType.dance;

  String formatTarget(int target) =>
      isTimeBased ? '${target}s Hold' : '$target Reps';

  Color get accentColor => switch (this) {
        ExerciseType.handRaise => AppColors.handRaise,
        ExerciseType.postureCheck => AppColors.postureCheck,
        ExerciseType.tPose => AppColors.tPose,
        ExerciseType.squats => AppColors.squats,
        ExerciseType.jumpingJacks => AppColors.jumpingJacks,
        ExerciseType.pushUps => AppColors.pushUps,
        ExerciseType.dance => AppColors.dance,
      };

  IconData get icon => switch (this) {
        ExerciseType.handRaise => Icons.waving_hand_rounded,
        ExerciseType.postureCheck => Icons.straighten_rounded,
        ExerciseType.tPose => Icons.accessibility_new_rounded,
        ExerciseType.squats => Icons.fitness_center_rounded,
        ExerciseType.jumpingJacks => Icons.directions_run_rounded,
        ExerciseType.pushUps => Icons.sports_gymnastics_rounded,
        ExerciseType.dance => Icons.music_note_rounded,
      };
}
