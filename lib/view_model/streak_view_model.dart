import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class StreakState {
  final int breaksToday;
  final int streakDays;
  final int totalReps;
  final bool isLoaded;

  const StreakState({
    this.breaksToday = 0,
    this.streakDays = 0,
    this.totalReps = 0,
    this.isLoaded = false,
  });

  StreakState copyWith({
    int? breaksToday,
    int? streakDays,
    int? totalReps,
    bool? isLoaded,
  }) {
    return StreakState(
      breaksToday: breaksToday ?? this.breaksToday,
      streakDays: streakDays ?? this.streakDays,
      totalReps: totalReps ?? this.totalReps,
      isLoaded: isLoaded ?? this.isLoaded,
    );
  }
}

class StreakViewModel extends Notifier<StreakState> {
  static const _kBreaksToday = 'desk_break_today_count';
  static const _kStreakDays = 'desk_break_streak_days';
  static const _kTotalReps = 'desk_break_total_reps';
  static const _kLastDate = 'desk_break_last_date';

  @override
  StreakState build() {
    _load();
    return const StreakState();
  }

  String _todayKey() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  String _yesterdayKey() {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    return '${yesterday.year}-${yesterday.month.toString().padLeft(2, '0')}-${yesterday.day.toString().padLeft(2, '0')}';
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final today = _todayKey();
    final lastDate = prefs.getString(_kLastDate);

    var breaksToday = prefs.getInt(_kBreaksToday) ?? 0;
    var streakDays = prefs.getInt(_kStreakDays) ?? 0;
    final totalReps = prefs.getInt(_kTotalReps) ?? 0;

    if (lastDate != today) {
      breaksToday = 0;
      if (lastDate != null && lastDate != _yesterdayKey()) {
        streakDays = 0;
      }
    }

    state = StreakState(
      breaksToday: breaksToday,
      streakDays: streakDays,
      totalReps: totalReps,
      isLoaded: true,
    );
  }

  Future<void> recordBreakCompleted({required int repsCompleted}) async {
    final prefs = await SharedPreferences.getInstance();
    final today = _todayKey();
    final lastDate = prefs.getString(_kLastDate);

    final nextBreaksToday = (lastDate == today ? state.breaksToday : 0) + 1;
    final nextStreak = lastDate == today
        ? (state.streakDays == 0 ? 1 : state.streakDays)
        : (lastDate == _yesterdayKey() ? state.streakDays + 1 : 1);
    final nextTotalReps = state.totalReps + repsCompleted;

    await prefs.setString(_kLastDate, today);
    await prefs.setInt(_kBreaksToday, nextBreaksToday);
    await prefs.setInt(_kStreakDays, nextStreak);
    await prefs.setInt(_kTotalReps, nextTotalReps);

    state = StreakState(
      breaksToday: nextBreaksToday,
      streakDays: nextStreak,
      totalReps: nextTotalReps,
      isLoaded: true,
    );
  }
}

final streakProvider =
    NotifierProvider<StreakViewModel, StreakState>(StreakViewModel.new);
