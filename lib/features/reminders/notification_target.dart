/// Where a tapped notification or widget leads. Pure, so that it can be tested.
library;

import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/remote/remote_app.dart';

const shareActionId = 'share';

sealed class NotificationTarget {
  const NotificationTarget();

  /// Wird reminders carry the name of their category, as they always did.
  /// Null without a payload; home for one that is not understood.
  static NotificationTarget? parse(String? payload, {String? actionId}) {
    if (payload == null || payload.isEmpty) return null;
    if (payload == prayerPayload) return const PrayerTarget();
    if (payload.startsWith('adhan:')) {
      final sound = PrayerSound.byName(payload.substring(6));
      return PrayerTarget(adhan: sound?.isAdhan ?? false ? sound : null);
    }
    if (payload == myWirdPayload) return const MyWirdTarget();
    if (payload == memorizePayload) return const MemorizeTarget();
    if (payload == khatmaPayload) return const KhatmaTarget();
    if (payload == quranPayload) return const QuranTarget();
    final kind = WirdKind.fromCategory(payload);
    if (kind != null) return WirdTarget(kind);
    final colon = payload.indexOf(':');
    final rest = payload.substring(colon + 1);
    return switch (payload.substring(0, colon < 0 ? 0 : colon)) {
      'dhikr' => DhikrTarget(rest, share: actionId == shareActionId),
      'share' => SharePictureTarget(rest),
      'chapter' => switch (Chapter.fromCategory(rest)) {
        final Chapter chapter => ChapterTarget(chapter),
        null => const HomeTarget(),
      },
      'library' => LibraryTarget(rest.isEmpty ? null : rest),
      'message' => MessageTarget(RemoteAction.parse(rest)),
      _ => const HomeTarget(),
    };
  }

  static const prayerPayload = 'prayer';
  static String adhanPayload(PrayerSound sound) => 'adhan:${sound.name}';
  static const myWirdPayload = 'mywird';
  static const memorizePayload = 'memorize';
  static const khatmaPayload = 'khatma';
  static const quranPayload = 'quran';
  static String dhikrPayload(String id) => 'dhikr:$id';
  static String sharePayload(String id) => 'share:$id';
  static String libraryPayload([String id = '']) => 'library:$id';
  static String messagePayload(RemoteAction? action) =>
      'message:${action?.encode() ?? ''}';
  static String chapterPayload(Chapter chapter) => 'chapter:${chapter.name}';
}

class WirdTarget extends NotificationTarget {
  const WirdTarget(this.kind);

  final WirdKind kind;
}

class DhikrTarget extends NotificationTarget {
  const DhikrTarget(this.id, {this.share = false});

  final String id;

  /// The share sheet opens over the dhikr.
  final bool share;
}

/// The share sheet over the home screen, for a weekly picture.
class SharePictureTarget extends NotificationTarget {
  const SharePictureTarget(this.id);

  final String id;
}

class ChapterTarget extends NotificationTarget {
  const ChapterTarget(this.chapter);

  final Chapter chapter;
}

/// Something new in the online library, or its list when it is several things.
class LibraryTarget extends NotificationTarget {
  const LibraryTarget(this.id);

  final String? id;
}

/// A message of the owner: its action, or the home screen with its card.
class MessageTarget extends NotificationTarget {
  const MessageTarget(this.action);

  final RemoteAction? action;
}

class HomeTarget extends NotificationTarget {
  const HomeTarget();
}

/// The prayer times screen.
class PrayerTarget extends NotificationTarget {
  const PrayerTarget({this.adhan});

  /// The adhan to play whole, on an iPhone, whose notification only holds its
  /// beginning.
  final PrayerSound? adhan;
}

/// The wird of the user.
class MyWirdTarget extends NotificationTarget {
  const MyWirdTarget();
}

/// The khatma and today's part of it.
class KhatmaTarget extends NotificationTarget {
  const KhatmaTarget();
}

/// The Quran tab, for the daily reading.
class QuranTarget extends NotificationTarget {
  const QuranTarget();
}

/// The reviews that are due.
class MemorizeTarget extends NotificationTarget {
  const MemorizeTarget();
}

/// Keeps a tap that arrives before the app can open anything.
class TargetInbox {
  void Function(NotificationTarget)? _open;
  NotificationTarget? _waiting;

  void add(NotificationTarget target) {
    final open = _open;
    if (open == null) {
      _waiting = target;
    } else {
      open(target);
    }
  }

  /// Later targets go straight to [open]. Returns the one that had to wait.
  NotificationTarget? attach(void Function(NotificationTarget) open) {
    _open = open;
    final waiting = _waiting;
    _waiting = null;
    return waiting;
  }
}
