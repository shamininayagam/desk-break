import 'dart:async';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import '../../core/camera/camera_input_bridge.dart';
import '../../core/navigation/app_router.dart';
import '../../core/pose/pose_painter.dart';
import '../../core/services/audio_cue_service.dart';
import '../../model/workout/break_routine.dart';
import '../../model/workout/controller/workout_task_controller.dart';
import '../../model/workout/detector/workout_task_detector.dart';
import '../../model/workout/exercise_type.dart';
import '../../model/workout/task_journey_state.dart';
import '../../model/workout/workout_session_result.dart';
import '../../ui/src/tokens/app_colors.dart';
import '../../ui/src/tokens/app_radius.dart';
import '../../ui/src/tokens/app_spacing.dart';
import '../../ui/src/tokens/app_typography.dart';
import '../../view_model/streak_view_model.dart';
import 'widgets/circular_rep_ring.dart';

class WorkoutSessionScreen extends ConsumerStatefulWidget {
  final BreakRoutine routine;

  const WorkoutSessionScreen({super.key, required this.routine});

  @override
  ConsumerState<WorkoutSessionScreen> createState() =>
      _WorkoutSessionScreenState();
}

class _WorkoutSessionScreenState extends ConsumerState<WorkoutSessionScreen> {
  final WorkoutTaskController _controller = WorkoutTaskController();
  final AudioCueService _audioCues = AudioCueService();
  final DateTime _sessionStart = DateTime.now();

  StreamSubscription<List<Pose>>? _posesSub;
  StreamSubscription<WorkoutFrameUpdate>? _updatesSub;

  int _stepIndex = 0;
  int _invalidAttemptsForStep = 0;
  int _lastSpokenCount = 0;
  bool _wasShallow = false;
  bool _isTransitioningStep = false;
  bool _isCameraReady = false;
  bool _showSkeleton = true;
  bool _isMuted = false;
  String? _errorMessage;

  List<Pose> _poses = [];
  WorkoutFrameUpdate? _latestUpdate;
  final List<StepSummary> _completedSteps = [];

  RoutineStep get _currentStep => widget.routine.steps[_stepIndex];

  @override
  void initState() {
    super.initState();
    _initSession();
  }

  Future<void> _initSession() async {
    try {
      await _audioCues.initialize();
      await _controller.initializeCamera();
      if (!mounted) return;

      _posesSub = _controller.onPoses.listen((poses) {
        if (mounted) setState(() => _poses = poses);
      });

      _updatesSub = _controller.onUpdates.listen(_handleUpdate);

      await _startCurrentStep();
      if (mounted) {
        setState(() => _isCameraReady = true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = 'Camera unavailable: $e');
      }
    }
  }

  Future<void> _startCurrentStep() async {
    _invalidAttemptsForStep = 0;
    _lastSpokenCount = 0;
    _wasShallow = false;
    _latestUpdate = WorkoutFrameUpdate(
      currentCount: 0,
      targetCount: _currentStep.target,
      progress: 0.0,
      journey: TaskJourneyState.ready,
      coachMessage: _currentStep.exercise.description,
      isCompleted: false,
    );
    await _controller.startExercise(
      exercise: _currentStep.exercise,
      target: _currentStep.target,
    );
  }

  void _handleUpdate(WorkoutFrameUpdate update) {
    if (!mounted || _isTransitioningStep) return;

    if (update.isShallow && !_wasShallow) {
      _invalidAttemptsForStep++;
      _audioCues.onShallowWarning(update.coachMessage);
    }
    _wasShallow = update.isShallow;

    if (!_currentStep.exercise.isTimeBased &&
        update.currentCount > _lastSpokenCount &&
        !update.isCompleted) {
      _lastSpokenCount = update.currentCount;
      _audioCues.onRepCounted(update.currentCount);
    }

    setState(() => _latestUpdate = update);

    if (update.isCompleted) {
      _audioCues.onStepCompleted();
      _onStepCompleted(update);
    }
  }

  Future<void> _onStepCompleted(WorkoutFrameUpdate update) async {
    _isTransitioningStep = true;
    _completedSteps.add(
      StepSummary(
        exercise: _currentStep.exercise,
        completedCount: _currentStep.target,
        invalidAttempts: _invalidAttemptsForStep,
      ),
    );

    if (_stepIndex < widget.routine.steps.length - 1) {
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (!mounted) return;
      setState(() {
        _stepIndex++;
        _isTransitioningStep = false;
      });
      await _startCurrentStep();
      return;
    }

    await _controller.stopStream();
    final summary = BreakSessionSummary(
      routine: widget.routine,
      steps: List.unmodifiable(_completedSteps),
      elapsed: DateTime.now().difference(_sessionStart),
    );

    await ref
        .read(streakProvider.notifier)
        .recordBreakCompleted(repsCompleted: summary.totalReps);

    if (mounted) {
      context.pushReplacement(AppRoutes.summary, extra: summary);
    }
  }

  @override
  void dispose() {
    _posesSub?.cancel();
    _updatesSub?.cancel();
    _audioCues.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final step = _currentStep;
    final exercise = step.exercise;
    final update = _latestUpdate;
    final cameraController = _controller.cameraController;
    final cameraDesc = _controller.cameraDescription;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            children: [
              _WorkoutTopBar(
                title: exercise.displayName,
                stepLabel: widget.routine.steps.length > 1
                    ? 'Step ${_stepIndex + 1} of ${widget.routine.steps.length}'
                    : exercise.postureLabel,
                showSkeleton: _showSkeleton,
                isMuted: _isMuted,
                onToggleSkeleton: () =>
                    setState(() => _showSkeleton = !_showSkeleton),
                onToggleMute: () {
                  setState(() => _isMuted = !_isMuted);
                  _audioCues.isMuted = _isMuted;
                },
                onClose: () => context.pop(),
              ),
              const SizedBox(height: AppSpacing.sm),
              Expanded(
                child: _CameraViewfinderCard(
                  isReady: _isCameraReady,
                  errorMessage: _errorMessage,
                  cameraController: cameraController,
                  cameraDescription: cameraDesc,
                  poses: _poses,
                  showSkeleton: _showSkeleton,
                  isOutOfFrame: update?.isOutOfFrame ?? false,
                  diagnosticLabel: update?.diagnosticLabel,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _CoachBanner(
                message: update?.coachMessage ?? exercise.description,
                isWarning: update?.isShallow ?? false,
                isSuccess: update?.isCompleted ?? false,
              ),
              const SizedBox(height: AppSpacing.md),
              CircularRepRing(
                currentCount: update?.currentCount ?? 0,
                targetCount: step.target,
                progress: update?.progress ?? 0.0,
                accentColor: exercise.accentColor,
                isTimeBased: exercise.isTimeBased,
                dimmed: update?.isOutOfFrame ?? false,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WorkoutTopBar extends StatelessWidget {
  final String title;
  final String stepLabel;
  final bool showSkeleton;
  final bool isMuted;
  final VoidCallback onToggleSkeleton;
  final VoidCallback onToggleMute;
  final VoidCallback onClose;

  const _WorkoutTopBar({
    required this.title,
    required this.stepLabel,
    required this.showSkeleton,
    required this.isMuted,
    required this.onToggleSkeleton,
    required this.onToggleMute,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          onPressed: onClose,
          icon: const Icon(Icons.close_rounded),
          tooltip: 'End Break',
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(title, style: AppTypography.title),
              Text(stepLabel, style: AppTypography.caption),
            ],
          ),
        ),
        IconButton(
          onPressed: onToggleMute,
          icon: Icon(
            isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
            color: isMuted ? AppColors.textMuted : AppColors.secondary,
          ),
          tooltip: 'Toggle Audio Cues',
        ),
        IconButton(
          onPressed: onToggleSkeleton,
          icon: Icon(
            showSkeleton
                ? Icons.visibility_rounded
                : Icons.visibility_off_rounded,
            color: showSkeleton ? AppColors.secondary : AppColors.textMuted,
          ),
          tooltip: 'Toggle Skeleton Overlay',
        ),
      ],
    );
  }
}

class _CameraViewfinderCard extends StatelessWidget {
  final bool isReady;
  final String? errorMessage;
  final CameraController? cameraController;
  final CameraDescription? cameraDescription;
  final List<Pose> poses;
  final bool showSkeleton;
  final bool isOutOfFrame;
  final String? diagnosticLabel;

  const _CameraViewfinderCard({
    required this.isReady,
    required this.errorMessage,
    required this.cameraController,
    required this.cameraDescription,
    required this.poses,
    required this.showSkeleton,
    required this.isOutOfFrame,
    required this.diagnosticLabel,
  });

  @override
  Widget build(BuildContext context) {
    if (errorMessage != null) {
      return Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: AppRadius.viewfinder,
          border: Border.all(color: AppColors.border),
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Text(
              errorMessage!,
              textAlign: TextAlign.center,
              style: AppTypography.body.copyWith(color: AppColors.danger),
            ),
          ),
        ),
      );
    }

    if (!isReady ||
        cameraController == null ||
        !cameraController!.value.isInitialized) {
      return Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: AppRadius.viewfinder,
        ),
        child: const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }

    final previewSize = cameraController!.value.previewSize;
    final rawSize = previewSize != null
        ? Size(previewSize.width, previewSize.height)
        : const Size(1280, 720);
    final rotation = cameraDescription != null
        ? CameraInputBridge.calculateRotation(
            sensorOrientation: cameraDescription!.sensorOrientation,
            lensDirection: cameraDescription!.lensDirection,
            deviceOrientation: cameraController!.value.deviceOrientation,
          )
        : InputImageRotation.rotation270deg;
    final isRotated = rotation == InputImageRotation.rotation90deg ||
        rotation == InputImageRotation.rotation270deg;
    final displayWidth = isRotated ? rawSize.height : rawSize.width;
    final displayHeight = isRotated ? rawSize.width : rawSize.height;

    return ClipRRect(
      borderRadius: AppRadius.viewfinder,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: isOutOfFrame ? 0.55 : 1.0,
        child: Stack(
          fit: StackFit.expand,
          children: [
            FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(
                width: displayWidth,
                height: displayHeight,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CameraPreview(cameraController!),
                    if (showSkeleton)
                      CustomPaint(
                        painter: PosePainter(
                          poses: poses,
                          imageSize: rawSize,
                          rotation: rotation,
                          isFrontCamera:
                              cameraDescription?.lensDirection ==
                              CameraLensDirection.front,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (diagnosticLabel != null)
              Positioned(
                top: AppSpacing.sm,
                right: AppSpacing.sm,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xxs,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.background.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    diagnosticLabel!,
                    style: AppTypography.caption.copyWith(
                      color: AppColors.secondary,
                      fontWeight: FontWeight.w700,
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

class _CoachBanner extends StatelessWidget {
  final String message;
  final bool isWarning;
  final bool isSuccess;

  const _CoachBanner({
    required this.message,
    required this.isWarning,
    required this.isSuccess,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor = isSuccess
        ? AppColors.success
        : (isWarning ? AppColors.warning : AppColors.border);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.card,
        border: Border.all(color: borderColor),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: AppTypography.body.copyWith(
          color: isWarning ? AppColors.warning : AppColors.textPrimary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
