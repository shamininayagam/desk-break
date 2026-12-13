import 'package:go_router/go_router.dart';

import '../../core/permissions/camera_permission_gate.dart';
import '../../model/workout/break_routine.dart';
import '../../model/workout/workout_session_result.dart';
import '../../views/home/home_screen.dart';
import '../../views/summary/break_summary_screen.dart';
import '../../views/workout/workout_session_screen.dart';

abstract final class AppRoutes {
  static const String home = '/';
  static const String workout = '/workout';
  static const String summary = '/summary';
}

final GoRouter appRouter = GoRouter(
  initialLocation: AppRoutes.home,
  routes: [
    GoRoute(
      path: AppRoutes.home,
      builder: (context, state) => const CameraPermissionGate(
        child: HomeScreen(),
      ),
    ),
    GoRoute(
      path: AppRoutes.workout,
      builder: (context, state) {
        final routine = state.extra as BreakRoutine? ?? BreakRoutine.presets.first;
        return WorkoutSessionScreen(routine: routine);
      },
    ),
    GoRoute(
      path: AppRoutes.summary,
      builder: (context, state) {
        final summary = state.extra;
        if (summary is! BreakSessionSummary) {
          return const CameraPermissionGate(child: HomeScreen());
        }
        return BreakSummaryScreen(summary: summary);
      },
    ),
  ],
);
