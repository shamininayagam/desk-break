import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/navigation/app_router.dart';
import '../../model/workout/break_routine.dart';
import '../../model/workout/exercise_type.dart';
import '../../ui/src/tokens/app_colors.dart';
import '../../ui/src/tokens/app_spacing.dart';
import '../../ui/src/tokens/app_typography.dart';
import '../../view_model/focus_timer_view_model.dart';
import '../../view_model/streak_view_model.dart';
import 'widgets/circuit_card.dart';
import 'widgets/exercise_tile_card.dart';
import 'widgets/focus_timer_card.dart';
import 'widgets/streak_header_card.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final streak = ref.watch(streakProvider);
    final focusTimer = ref.watch(focusTimerProvider);
    final focusNotifier = ref.read(focusTimerProvider.notifier);

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.xl,
              ),
              sliver: SliverList.list(
                children: [
                  const Text('DeskBreak', style: AppTypography.display),
                  const SizedBox(height: AppSpacing.xxs),
                  const Text(
                    'On-device pose-guided micro-workouts for desk workers.',
                    style: AppTypography.body,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  StreakHeaderCard(streak: streak),
                  const SizedBox(height: AppSpacing.md),
                  FocusTimerCard(
                    state: focusTimer,
                    onSelectDuration: focusNotifier.selectDuration,
                    onTogglePostureCheckIns:
                        focusNotifier.togglePostureCheckIns,
                    onStart: focusNotifier.start,
                    onPause: focusNotifier.pause,
                    onReset: focusNotifier.reset,
                    onStartPostureCheck: () {
                      focusNotifier.dismissDueAction();
                      context.push(
                        AppRoutes.workout,
                        extra: BreakRoutine.single(ExerciseType.postureCheck),
                      );
                    },
                    onStartBreak: () {
                      focusNotifier.dismissDueAction();
                      context.push(
                        AppRoutes.workout,
                        extra: BreakRoutine.presets.first,
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  const Text(
                    '2-Minute Guided Circuits',
                    style: AppTypography.headline,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  for (final routine in BreakRoutine.presets) ...[
                    CircuitCard(
                      routine: routine,
                      onTap: () => context.push(AppRoutes.workout, extra: routine),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  const Text(
                    'Individual Exercises',
                    style: AppTypography.headline,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  const Text(
                    'Tap any movement for a quick standalone form check.',
                    style: AppTypography.body,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.xl,
              ),
              sliver: SliverGrid.count(
                crossAxisCount: 2,
                mainAxisSpacing: AppSpacing.sm,
                crossAxisSpacing: AppSpacing.sm,
                childAspectRatio: 1.25,
                children: [
                  for (final exercise in ExerciseType.values)
                    ExerciseTileCard(
                      exercise: exercise,
                      onTap: () => context.push(
                        AppRoutes.workout,
                        extra: BreakRoutine.single(exercise),
                      ),
                    ),
                ],
              ),
            ),
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.only(bottom: AppSpacing.lg),
                child: Center(
                  child: Text(
                    '100% On-Device BlazePose • Zero Video Stored',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
