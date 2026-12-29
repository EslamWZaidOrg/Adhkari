import 'dart:async';

import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/features/reminders/notification_target.dart';
import 'package:adhkari/features/reminders/reminder_ask.dart';
import 'package:adhkari/features/share/share_sheet.dart';
import 'package:adhkari/features/suggestions/welcome_presenter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// What started the app, if it was a notification or the widget. Set by
/// main().
final launchTargetProvider = Provider<NotificationTarget?>((ref) => null);

final linkOpenerProvider = Provider<LinkOpener>(LinkOpener.new);

/// Opens the screen of a tapped notification or widget, with home behind it.
class LinkOpener {
  LinkOpener(this._ref);

  final Ref _ref;
  DateTime? _openedAt;

  /// A link has just opened the app, so no welcome card may cover it.
  bool get openedJustNow {
    final at = _openedAt;
    return at != null &&
        _ref.read(clockProvider)().difference(at) < const Duration(seconds: 10);
  }

  /// Takes away what may cover a screen that a link is about to open.
  void makeWay() {
    _openedAt = _ref.read(clockProvider)();
    _ref.read(welcomePresenterProvider).dismiss();
    _ref.read(reminderAskProvider).dismiss();
  }

  void open(NotificationTarget target) {
    makeWay();
    final content = _ref.read(contentProvider);
    final router = _ref.read(routerProvider);
    final location = switch (target) {
      WirdTarget(:final kind) =>
        content.has(kind) ? AppRoutes.session(kind) : null,
      DhikrTarget(:final id) =>
        content.byId(id) == null ? null : AppRoutes.dhikr(id),
      ChapterTarget(:final chapter) =>
        content.inChapter(chapter).isEmpty ? null : AppRoutes.chapter(chapter),
      PrayerTarget() => AppRoutes.prayerTimes,
      HomeTarget() => null,
    };
    router.go(AppRoutes.home);
    if (location == null) return;
    router.push(location).ignore();
    if (target case DhikrTarget(:final id, share: true)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final context = _ref.read(navigatorKeysProvider).root.currentContext;
        if (context != null && context.mounted) {
          unawaited(showShareSheet(context, content.byId(id)!));
        }
      });
    }
  }
}
