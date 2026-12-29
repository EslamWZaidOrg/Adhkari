import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/database.dart';

/// The most times the user can choose for a dhikr of their wird.
const maxMyWirdTimes = 1000;

/// One dhikr of the wird that the user built, with the user's number of times.
class MyWirdEntry {
  const MyWirdEntry(this.dhikr, this.item);

  final Dhikr dhikr;
  final MyWirdItem item;

  /// The user's number of times.
  int get times => item.times.clamp(1, maxMyWirdTimes);
}

/// The stored [items] with their texts. A record that the content no longer
/// has, or that is not counted, is left out without a word: it stays stored and
/// comes back with the content.
List<MyWirdEntry> resolveMyWird(
  ContentLibrary content,
  List<MyWirdItem> items,
) => [
  for (final item in items)
    if (content.byId(item.dhikrId) case final dhikr? when dhikr.isCounted)
      MyWirdEntry(dhikr, item),
];
