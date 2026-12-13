import 'package:flutter/material.dart';
import '../../../ui/src/tokens/app_colors.dart';
import '../../../ui/src/tokens/app_radius.dart';
import '../../../ui/src/tokens/app_spacing.dart';
import '../../../ui/src/tokens/app_typography.dart';
import '../../../view_model/streak_view_model.dart';

class StreakHeaderCard extends StatelessWidget {
  final StreakState streak;

  const StreakHeaderCard({super.key, required this.streak});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.card,
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          _StatColumn(
            label: 'Breaks Today',
            value: '${streak.breaksToday}',
            accent: AppColors.secondary,
          ),
          const _VerticalDivider(),
          _StatColumn(
            label: 'Day Streak',
            value: '${streak.streakDays}',
            accent: AppColors.warning,
          ),
          const _VerticalDivider(),
          _StatColumn(
            label: 'Total Reps',
            value: '${streak.totalReps}',
            accent: AppColors.primary,
          ),
        ],
      ),
    );
  }
}

class _StatColumn extends StatelessWidget {
  final String label;
  final String value;
  final Color accent;

  const _StatColumn({
    required this.label,
    required this.value,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: AppTypography.headline.copyWith(color: accent, fontSize: 24),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(label, style: AppTypography.caption),
        ],
      ),
    );
  }
}

class _VerticalDivider extends StatelessWidget {
  const _VerticalDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 36,
      color: AppColors.border,
    );
  }
}
