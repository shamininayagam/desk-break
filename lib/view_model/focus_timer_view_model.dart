import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/services/notification_service.dart';

enum FocusDueAction {
  none,
  postureCheckDue,
  breakDue,
}

class FocusTimerState {
  final int selectedMinutes;
  final int remainingSeconds;
  final int postureIntervalSeconds;
  final bool isRunning;
  final bool postureCheckInsEnabled;
  final FocusDueAction dueAction;

  const FocusTimerState({
    this.selectedMinutes = 25,
    this.remainingSeconds = 25 * 60,
    this.postureIntervalSeconds = 300,
    this.isRunning = false,
    this.postureCheckInsEnabled = true,
    this.dueAction = FocusDueAction.none,
  });

  int get totalSeconds => selectedMinutes * 60;
  int get elapsedSeconds => (totalSeconds - remainingSeconds).clamp(0, totalSeconds);

  double get progress =>
      totalSeconds <= 0 ? 0.0 : (elapsedSeconds / totalSeconds).clamp(0.0, 1.0);

  String get formattedRemaining {
    final mins = (remainingSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (remainingSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  FocusTimerState copyWith({
    int? selectedMinutes,
    int? remainingSeconds,
    int? postureIntervalSeconds,
    bool? isRunning,
    bool? postureCheckInsEnabled,
    FocusDueAction? dueAction,
  }) {
    return FocusTimerState(
      selectedMinutes: selectedMinutes ?? this.selectedMinutes,
      remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      postureIntervalSeconds:
          postureIntervalSeconds ?? this.postureIntervalSeconds,
      isRunning: isRunning ?? this.isRunning,
      postureCheckInsEnabled:
          postureCheckInsEnabled ?? this.postureCheckInsEnabled,
      dueAction: dueAction ?? this.dueAction,
    );
  }
}

class FocusTimerViewModel extends Notifier<FocusTimerState> {
  Timer? _timer;

  @override
  FocusTimerState build() {
    ref.onDispose(() {
      _timer?.cancel();
    });
    return const FocusTimerState();
  }

  void selectDuration(int minutes) {
    _timer?.cancel();
    NotificationService.instance.cancelAll();
    state = state.copyWith(
      selectedMinutes: minutes,
      remainingSeconds: minutes * 60,
      isRunning: false,
      dueAction: FocusDueAction.none,
    );
  }

  void togglePostureCheckIns(bool enabled) {
    state = state.copyWith(postureCheckInsEnabled: enabled);
    if (state.isRunning) {
      NotificationService.instance.scheduleFocusSession(
        durationSeconds: state.remainingSeconds,
        schedulePostureCheckIns: enabled,
        postureIntervalSeconds: state.postureIntervalSeconds,
      );
    }
  }

  void start() {
    if (state.isRunning) return;
    final nextRemaining =
        state.remainingSeconds <= 0 ? state.totalSeconds : state.remainingSeconds;
    state = state.copyWith(
      remainingSeconds: nextRemaining,
      isRunning: true,
      dueAction: FocusDueAction.none,
    );
    NotificationService.instance.scheduleFocusSession(
      durationSeconds: nextRemaining,
      schedulePostureCheckIns: state.postureCheckInsEnabled,
      postureIntervalSeconds: state.postureIntervalSeconds,
    );
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
  }

  void pause() {
    _timer?.cancel();
    NotificationService.instance.cancelAll();
    state = state.copyWith(isRunning: false);
  }

  void reset() {
    _timer?.cancel();
    NotificationService.instance.cancelAll();
    state = state.copyWith(
      remainingSeconds: state.totalSeconds,
      isRunning: false,
      dueAction: FocusDueAction.none,
    );
  }

  void dismissDueAction() {
    state = state.copyWith(dueAction: FocusDueAction.none);
  }

  /// Advances the focus timer by 1 second. Exposed for deterministic testing.
  void tick() {
    if (!state.isRunning) return;

    final nextRemaining = (state.remainingSeconds - 1).clamp(0, state.totalSeconds);
    if (nextRemaining <= 0) {
      _timer?.cancel();
      state = state.copyWith(
        remainingSeconds: 0,
        isRunning: false,
        dueAction: FocusDueAction.breakDue,
      );
      return;
    }

    final elapsed = state.totalSeconds - nextRemaining;
    var nextDueAction = state.dueAction;
    if (state.postureCheckInsEnabled &&
        state.postureIntervalSeconds > 0 &&
        elapsed > 0 &&
        elapsed % state.postureIntervalSeconds == 0) {
      nextDueAction = FocusDueAction.postureCheckDue;
    }

    state = state.copyWith(
      remainingSeconds: nextRemaining,
      dueAction: nextDueAction,
    );
  }
}

final focusTimerProvider =
    NotifierProvider<FocusTimerViewModel, FocusTimerState>(
  FocusTimerViewModel.new,
);
