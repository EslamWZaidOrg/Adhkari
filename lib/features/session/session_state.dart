import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';

class SessionItem {
  const SessionItem(
    this.dhikr, {
    this.count = 0,
    this.skipped = false,
    this._times,
  });

  final Dhikr dhikr;
  final int? _times;

  /// How many times it is said in this reading: the number of the content,
  /// unless the user chose another one for a wird of their own.
  int get times => _times ?? dhikr.repeat;

  final int count;
  final bool skipped;

  bool get isComplete => count >= times;
  bool get isOpen => !isComplete && !skipped;

  SessionItem copyWith({int? count, bool? skipped}) => SessionItem(
    dhikr,
    count: count ?? this.count,
    skipped: skipped ?? this.skipped,
    times: _times,
  );
}

/// An immutable reading of one wird. All counting rules live here.
class SessionState {
  const SessionState({
    this.kind,
    required this.day,
    required this.items,
    this.index = 0,
    this.minutes,
    this.history = const [],
    this.finished = false,
  });

  /// Null for the wird that the user built.
  final WirdKind? kind;
  final String day;
  final List<SessionItem> items;
  final int index;

  /// The chosen time limit, or null for the full wird.
  final int? minutes;

  /// Index of the item behind each count, newest last. Used by undo.
  final List<int> history;

  /// True when the closing view is shown.
  final bool finished;

  SessionItem get current => items[index];
  int get completeCount => items.where((i) => i.isComplete).length;
  int get skippedCount => items.where((i) => i.skipped).length;
  bool get hasOpenItems => items.any((i) => i.isOpen);

  bool get canUndo => history.isNotEmpty || (!finished && current.count > 0);

  SessionState copyWith({
    List<SessionItem>? items,
    int? index,
    List<int>? history,
    bool? finished,
  }) => SessionState(
    kind: kind,
    day: day,
    items: items ?? this.items,
    index: index ?? this.index,
    minutes: minutes,
    history: history ?? this.history,
    finished: finished ?? this.finished,
  );

  SessionState _withItem(int at, SessionItem item) =>
      copyWith(items: [...items]..[at] = item);

  /// Adds one count. A complete item does not count further.
  SessionState increment() {
    if (finished || current.isComplete) return this;
    return _withItem(
      index,
      current.copyWith(count: current.count + 1, skipped: false),
    ).copyWith(history: [...history, index]);
  }

  /// Takes back the last count, returning to the dhikr it belonged to.
  SessionState undo() {
    if (!canUndo) return this;
    final at = history.isEmpty ? index : history.last;
    return _withItem(
      at,
      items[at].copyWith(count: items[at].count - 1),
    ).copyWith(
      index: at,
      finished: false,
      history: history.isEmpty
          ? history
          : history.sublist(0, history.length - 1),
    );
  }

  /// Moves to the next open item, or finishes when there is none.
  SessionState advance() {
    for (var step = 1; step <= items.length; step++) {
      final at = (index + step) % items.length;
      if (items[at].isOpen) return copyWith(index: at);
    }
    return copyWith(finished: true);
  }

  /// Moves on from a dhikr that needs nothing more: to the next open one, and
  /// with none open to the following one in order, then to the closing view, so
  /// that a finished wird can still be browsed.
  SessionState forward() {
    if (hasOpenItems) return advance();
    return index + 1 < items.length
        ? goTo(index + 1)
        : copyWith(finished: true);
  }

  /// Shows the item at [at] without marking anything.
  SessionState goTo(int at) =>
      copyWith(index: at.clamp(0, items.length - 1), finished: false);

  SessionState skip() {
    final marked = current.isComplete
        ? this
        : _withItem(index, current.copyWith(skipped: true));
    return marked.advance();
  }

  bool get canGoBack => finished || index > 0;

  SessionState previous() {
    if (finished) return copyWith(finished: false);
    return index == 0 ? this : copyWith(index: index - 1);
  }

  /// Opens the skipped items again.
  SessionState reopenSkipped() {
    final first = items.indexWhere((i) => i.skipped);
    if (first < 0) return this;
    return copyWith(
      items: [for (final i in items) i.copyWith(skipped: false)],
      index: first,
      finished: false,
    );
  }
}
