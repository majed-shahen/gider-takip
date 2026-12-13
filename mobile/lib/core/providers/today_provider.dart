import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What time it is now. Tests override it to move the clock.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

DateTime dateOnly(DateTime t) => DateTime(t.year, t.month, t.day);

/// Today's date (no time), for everything that shows "this month", "today",
/// "Kira yarın" etc. Unlike reading DateTime.now() once, it moves on at
/// midnight and when the app comes back from the background
/// ([todayRefreshProvider]), so a screen left open overnight isn't stale.
///
/// The state changes only when the day changes, so a resume on the same day
/// rebuilds nothing. Providers that only care about the month watch
/// [currentMonthProvider] instead.
class TodayNotifier extends Notifier<DateTime> {
  @override
  DateTime build() => dateOnly(ref.read(clockProvider)());

  /// Reads the clock again; changes the state only on a new day.
  void refresh() {
    final today = dateOnly(ref.read(clockProvider)());
    if (today != state) state = today;
  }
}

final todayProvider = NotifierProvider<TodayNotifier, DateTime>(
  TodayNotifier.new,
);

/// The 1st of the current month. Changes only when the month does, so
/// monthly totals don't recompute at every midnight.
final currentMonthProvider = Provider<DateTime>((ref) {
  final today = ref.watch(todayProvider);
  return DateTime(today.year, today.month);
});

/// Refreshes [todayProvider] just after midnight and on every resume. Kept
/// alive by App (ref.listen), so plain provider tests have no timers.
final todayRefreshProvider = Provider<void>((ref) {
  Timer? timer;

  void schedule() {
    timer?.cancel();
    final now = ref.read(clockProvider)();
    final midnight = DateTime(now.year, now.month, now.day + 1);
    // A second late, so the clock surely reads the new day.
    timer = Timer(midnight.difference(now) + const Duration(seconds: 1), () {
      ref.read(todayProvider.notifier).refresh();
      schedule();
    });
  }

  schedule();
  final lifecycle = AppLifecycleListener(
    onResume: () {
      ref.read(todayProvider.notifier).refresh();
      // Timers can be late while the phone sleeps: start again from now.
      schedule();
    },
  );
  ref.onDispose(() {
    timer?.cancel();
    lifecycle.dispose();
  });
});
