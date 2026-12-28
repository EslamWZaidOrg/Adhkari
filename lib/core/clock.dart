import 'dart:async';

import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The only source of the current time, so that tests can replace it.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// The current time, refreshed every minute and when the app is resumed.
final nowProvider = NotifierProvider<NowController, DateTime>(
  NowController.new,
);

class NowController extends Notifier<DateTime> {
  @override
  DateTime build() {
    final timer = Timer.periodic(const Duration(minutes: 1), (_) => refresh());
    ref.onDispose(timer.cancel);
    return ref.watch(clockProvider)();
  }

  void refresh() => state = ref.read(clockProvider)();
}

final todayProvider = Provider<String>((ref) {
  final bounds = ref.watch(settingsProvider.select((s) => s.bounds));
  return bounds.dayKeyAt(ref.watch(nowProvider));
});

final dayLightProvider = Provider<DayLight>((ref) {
  final bounds = ref.watch(settingsProvider.select((s) => s.bounds));
  return bounds.lightAt(ref.watch(nowProvider));
});
