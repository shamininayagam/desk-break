import 'package:flutter/material.dart';
import '../../../model/workout/break_routine.dart';
import '../../../model/workout/exercise_type.dart';
import '../../../ui/src/tokens/app_colors.dart';
import '../../../ui/src/tokens/app_radius.dart';
import '../../../ui/src/tokens/app_spacing.dart';
import '../../../ui/src/tokens/app_typography.dart';

class CircuitCard extends StatelessWidget {
  final BreakRoutine routine;
  final VoidCallback onTap;

  const CircuitCard({
    super.key,
    required this.routine,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final stepSummary = routine.steps
        .map((s) => '${s.exercise.displayName} (${s.exercise.formatTarget(s.target)})')
        .join('  •  ');

    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.card,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: AppRadius.card,
          border: Border.all(
            color: routine.accentColor.withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: routine.accentColor.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Icon(routine.icon, color: routine.accentColor),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(routine.title, style: AppTypography.title),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xs,
                          vertical: AppSpacing.xxs,
                        ),
                        decoration: BoxDecoration(
                          color: routine.accentColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                        child: Text(
                          routine.durationLabel,
                          style: AppTypography.caption.copyWith(
                            color: routine.accentColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(routine.subtitle, style: AppTypography.body),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    stepSummary,
                    style: AppTypography.caption.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
