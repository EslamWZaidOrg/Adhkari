import 'dart:async';

import 'package:adhkari/core/settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The only source of the current time, so that tests can replace it.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// The current time, refreshed as each minute begins and when the app is resumed.
final nowProvider = NotifierProvider<NowController, DateTime>(
  NowController.new,
);

class NowController extends Notifier<DateTime> {
  @override
  DateTime build() {
    ref.onDispose(() => _timer?.cancel());
    final now = ref.watch(clockProvider)();
    _wait(now);
    return now;
  }

  Timer? _timer;

  void refresh() {
    final now = state = ref.read(clockProvider)();
    _wait(now);
  }

  /// Until the next minute of the clock, not a minute from whenever the app
  /// was opened: a prayer must not come in up to a minute late.
  void _wait(DateTime now) {
    _timer?.cancel();
    final passed = Duration(
      seconds: now.second,
      milliseconds: now.millisecond,
      microseconds: now.microsecond,
    );
    _timer = Timer(const Duration(minutes: 1) - passed, refresh);
  }
}

final todayProvider = Provider<String>((ref) {
  final now = ref.watch(nowProvider);
  return ref.watch(settingsProvider.select((s) => s.dayKeyAt(now)));
});
