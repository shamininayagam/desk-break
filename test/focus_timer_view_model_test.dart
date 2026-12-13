import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:desk_break/view_model/focus_timer_view_model.dart';

void main() {
  group('FocusTimerViewModel', () {
    test('triggers 5-minute posture check-in and breakDue on completion', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final vm = container.read(focusTimerProvider.notifier);
      vm.selectDuration(25);
      vm.start();

      // Advance 300 seconds (5 minutes) -> postureCheckDue.
      for (var i = 0; i < 300; i++) {
        vm.tick();
      }
      var state = container.read(focusTimerProvider);
      expect(state.dueAction, FocusDueAction.postureCheckDue);
      expect(state.remainingSeconds, 25 * 60 - 300);

      vm.dismissDueAction();
      expect(
        container.read(focusTimerProvider).dueAction,
        FocusDueAction.none,
      );

      // Advance remaining seconds -> breakDue & timer stops.
      for (var i = 0; i < 25 * 60 - 300; i++) {
        vm.tick();
      }
      state = container.read(focusTimerProvider);
      expect(state.remainingSeconds, 0);
      expect(state.isRunning, isFalse);
      expect(state.dueAction, FocusDueAction.breakDue);
    });
  });
}
