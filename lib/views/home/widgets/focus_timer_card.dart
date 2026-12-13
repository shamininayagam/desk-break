import 'package:flutter/material.dart';
import '../../../ui/src/tokens/app_colors.dart';
import '../../../ui/src/tokens/app_radius.dart';
import '../../../ui/src/tokens/app_spacing.dart';
import '../../../ui/src/tokens/app_typography.dart';
import '../../../view_model/focus_timer_view_model.dart';

class FocusTimerCard extends StatelessWidget {
  final FocusTimerState state;
  final ValueChanged<int> onSelectDuration;
  final ValueChanged<bool> onTogglePostureCheckIns;
  final VoidCallback onStart;
  final VoidCallback onPause;
  final VoidCallback onReset;
  final VoidCallback onStartPostureCheck;
  final VoidCallback onStartBreak;

  const FocusTimerCard({
    super.key,
    required this.state,
    required this.onSelectDuration,
    required this.onTogglePostureCheckIns,
    required this.onStart,
    required this.onPause,
    required this.onReset,
    required this.onStartPostureCheck,
    required this.onStartBreak,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.card,
        border: Border.all(
          color: state.dueAction != FocusDueAction.none
              ? AppColors.secondary
              : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.timer_rounded,
                color: AppColors.primary,
                size: 20,
              ),
              const SizedBox(width: AppSpacing.xs),
              const Expanded(
                child: Text('Deep Work Focus Block', style: AppTypography.title),
              ),
              Text(
                state.formattedRemaining,
                style: AppTypography.headline.copyWith(
                  color: state.isRunning
                      ? AppColors.secondary
                      : AppColors.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              for (final mins in [25, 45, 60]) ...[
                _DurationChip(
                  minutes: mins,
                  selected: state.selectedMinutes == mins,
                  enabled: !state.isRunning,
                  onTap: () => onSelectDuration(mins),
                ),
                const SizedBox(width: AppSpacing.xs),
              ],
              const Spacer(),
              if (state.isRunning)
                OutlinedButton.icon(
                  onPressed: onPause,
                  icon: const Icon(Icons.pause_rounded, size: 18),
                  label: const Text('Pause'),
                )
              else
                ElevatedButton.icon(
                  onPressed: onStart,
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: Text(
                    state.remainingSeconds < state.totalSeconds
                        ? 'Resume'
                        : 'Start',
                  ),
                ),
              if (state.remainingSeconds < state.totalSeconds &&
                  !state.isRunning) ...[
                const SizedBox(width: AppSpacing.xs),
                IconButton(
                  onPressed: onReset,
                  icon: const Icon(Icons.refresh_rounded, size: 20),
                  tooltip: 'Reset Timer',
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              const Icon(
                Icons.straighten_rounded,
                size: 16,
                color: AppColors.postureCheck,
              ),
              const SizedBox(width: AppSpacing.xs),
              const Expanded(
                child: Text(
                  '5-min periodic posture check-ins',
                  style: AppTypography.caption,
                ),
              ),
              Switch.adaptive(
                value: state.postureCheckInsEnabled,
                activeTrackColor: AppColors.postureCheck,
                onChanged: onTogglePostureCheckIns,
              ),
            ],
          ),
          if (state.dueAction == FocusDueAction.postureCheckDue) ...[
            const SizedBox(height: AppSpacing.xs),
            _DueActionBanner(
              text: '5 minutes up — quick 10s posture check?',
              buttonLabel: 'Check Posture',
              accent: AppColors.postureCheck,
              onPressed: onStartPostureCheck,
            ),
          ] else if (state.dueAction == FocusDueAction.breakDue) ...[
            const SizedBox(height: AppSpacing.xs),
            _DueActionBanner(
              text: 'Focus block complete! Time to undo hunching.',
              buttonLabel: 'Start Break',
              accent: AppColors.secondary,
              onPressed: onStartBreak,
            ),
          ],
        ],
      ),
    );
  }
}

class _DurationChip extends StatelessWidget {
  final int minutes;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  const _DurationChip({
    required this.minutes,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xxs,
        ),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary.withValues(alpha: 0.2)
              : AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Text(
          '${minutes}m',
          style: AppTypography.caption.copyWith(
            color: selected ? AppColors.textPrimary : AppColors.textSecondary,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _DueActionBanner extends StatelessWidget {
  final String text;
  final String buttonLabel;
  final Color accent;
  final VoidCallback onPressed;

  const _DueActionBanner({
    required this.text,
    required this.buttonLabel,
    required this.accent,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.14),
        borderRadius: AppRadius.card,
        border: Border.all(color: accent),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: AppTypography.caption.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          TextButton(
            onPressed: onPressed,
            child: Text(
              buttonLabel,
              style: TextStyle(color: accent, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
