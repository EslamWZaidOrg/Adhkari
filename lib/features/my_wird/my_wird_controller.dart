import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/my_wird.dart';
import 'package:adhkari/features/session/reading_controller.dart';
import 'package:adhkari/features/session/session_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final myWirdItemsProvider = StreamProvider<List<MyWirdItem>>(
  (ref) => ref.watch(databaseProvider).watchMyWird(),
);

/// The wird of the user, or null while it is loading.
final myWirdProvider = Provider<List<MyWirdEntry>?>((ref) {
  final items = ref.watch(myWirdItemsProvider).value;
  return items == null
      ? null
      : resolveMyWird(ref.watch(contentProvider), items);
});

final _myWirdCountsTodayProvider = StreamProvider<List<MyWirdCount>>(
  (ref) =>
      ref.watch(databaseProvider).watchMyWirdCountsOn(ref.watch(todayProvider)),
);

/// Today's counts in the wird of the user, by dhikr.
final myWirdCountsProvider = Provider<Map<String, int>>(
  (ref) => {
    for (final c
        in ref.watch(_myWirdCountsTodayProvider).value ?? const <MyWirdCount>[])
      c.dhikrId: c.count,
  },
);

/// How many adhkar of the wird were said as many times as the user chose.
int myWirdDone(List<MyWirdEntry> wird, Map<String, int> counts) =>
    wird.where((e) => (counts[e.dhikr.id] ?? 0) >= e.times).length;

final myWirdSessionProvider =
    AsyncNotifierProvider.autoDispose<MyWirdController, SessionState>(
      MyWirdController.new,
    );

/// The reading of the wird of the user.
class MyWirdController extends ReadingController {
  @override
  Future<SessionState> load(String day) async {
    final wird = resolveMyWird(ref.read(contentProvider), await db.myWird());
    final counts = {for (final c in await db.myWirdCountsOn(day)) c.dhikrId: c};
    final stored = await db.myWirdDay(day);
    return resume(
      SessionState(
        day: day,
        items: [
          for (final e in wird)
            SessionItem(
              e.dhikr,
              times: e.times,
              count: (counts[e.dhikr.id]?.count ?? 0).clamp(0, e.times),
              skipped: counts[e.dhikr.id]?.skipped ?? false,
            ),
        ],
      ),
      stored?.currentId,
    );
  }

  @override
  Future<void> clear(String day) => db.restartMyWird(day);

  @override
  Future<void> store(SessionState state, SessionItem? changed) async {
    final currentId = state.current.dhikr.id;
    if (changed == null) {
      await db.saveMyWirdPosition(state.day, currentId);
    } else {
      await db.saveMyWirdStep(
        day: state.day,
        dhikrId: changed.dhikr.id,
        count: changed.count,
        skipped: changed.skipped,
        currentId: currentId,
      );
    }
    // Stored for later use; nothing shows completed days of this wird yet.
    if (changed != null && !state.hasOpenItems && state.completeCount > 0) {
      await db.completeMyWird(state.day, clock());
    }
  }
}
