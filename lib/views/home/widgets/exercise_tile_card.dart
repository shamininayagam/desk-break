import 'package:flutter/material.dart';
import '../../../model/workout/exercise_type.dart';
import '../../../ui/src/tokens/app_colors.dart';
import '../../../ui/src/tokens/app_radius.dart';
import '../../../ui/src/tokens/app_spacing.dart';
import '../../../ui/src/tokens/app_typography.dart';

class ExerciseTileCard extends StatelessWidget {
  final ExerciseType exercise;
  final VoidCallback onTap;

  const ExerciseTileCard({
    super.key,
    required this.exercise,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.card,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: AppRadius.card,
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(exercise.icon, color: exercise.accentColor, size: 28),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: AppSpacing.xxs,
                  ),
                  decoration: BoxDecoration(
                    color: exercise.accentColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Text(
                    exercise.postureLabel,
                    style: AppTypography.caption.copyWith(
                      color: exercise.accentColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(exercise.displayName, style: AppTypography.title),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  exercise.formatTarget(exercise.defaultTarget),
                  style: AppTypography.caption,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
