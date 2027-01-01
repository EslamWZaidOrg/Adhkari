import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/inbox.dart';
import 'package:adhkari/features/inbox/inbox_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final inboxProvider = StreamProvider.autoDispose<Inbox>(
  (ref) => ref.watch(databaseProvider).watchValue(inboxKey).map(parseInbox),
);

/// The lines of the page, newest first.
final inboxLinesProvider = Provider.autoDispose<List<InboxLine>>((ref) {
  // The minute that passed may have made one visible.
  ref.watch(nowProvider);
  final inbox = ref.watch(inboxProvider).value ?? const Inbox();
  return inboxLines(inbox.entries, ref.read(clockProvider)());
});
