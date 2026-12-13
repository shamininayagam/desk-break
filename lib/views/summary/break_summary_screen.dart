import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/navigation/app_router.dart';
import '../../model/workout/exercise_type.dart';
import '../../model/workout/workout_session_result.dart';
import '../../ui/src/tokens/app_colors.dart';
import '../../ui/src/tokens/app_radius.dart';
import '../../ui/src/tokens/app_spacing.dart';
import '../../ui/src/tokens/app_typography.dart';

class BreakSummaryScreen extends StatelessWidget {
  final BreakSessionSummary summary;

  const BreakSummaryScreen({super.key, required this.summary});

  @override
  Widget build(BuildContext context) {
    final accuracy = summary.overallFormAccuracy.toStringAsFixed(0);
    final seconds = summary.elapsed.inSeconds;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              const Icon(
                Icons.check_circle_rounded,
                size: 72,
                color: AppColors.success,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'DeskBreak Complete!',
                textAlign: TextAlign.center,
                style: AppTypography.display,
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                summary.routine.title,
                textAlign: TextAlign.center,
                style: AppTypography.body,
              ),
              const SizedBox(height: AppSpacing.xl),
              Row(
                children: [
                  _SummaryMetricCard(
                    label: 'Form Accuracy',
                    value: '$accuracy%',
                    accent: AppColors.success,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  _SummaryMetricCard(
                    label: 'Duration',
                    value: '${seconds}s',
                    accent: AppColors.secondary,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: AppRadius.card,
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Completed Steps', style: AppTypography.title),
                    const SizedBox(height: AppSpacing.sm),
                    for (final step in summary.steps)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              step.exercise.displayName,
                              style: AppTypography.body.copyWith(
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              step.exercise.formatTarget(step.completedCount),
                              style: AppTypography.caption.copyWith(
                                color: step.exercise.accentColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const Spacer(),
              ElevatedButton(
                onPressed: () => context.go(AppRoutes.home),
                child: const Text('Back to DeskBreak'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryMetricCard extends StatelessWidget {
  final String label;
  final String value;
  final Color accent;

  const _SummaryMetricCard({
    required this.label,
    required this.value,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: AppRadius.card,
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: AppTypography.metric.copyWith(color: accent),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(label, style: AppTypography.caption),
          ],
        ),
      ),
    );
  }
}
