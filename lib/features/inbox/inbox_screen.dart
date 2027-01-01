import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/app_info.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/host.dart';
import 'package:adhkari/core/inbox.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/inbox/inbox_providers.dart';
import 'package:adhkari/features/inbox/inbox_store.dart';
import 'package:adhkari/features/reminders/link_opener.dart';
import 'package:adhkari/features/reminders/notification_target.dart';
import 'package:adhkari/features/reminders/reminder_service.dart';
import 'package:adhkari/features/remote/remote_state.dart';
import 'package:adhkari/features/remote/remote_store.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The notifications that passed. Opening it marks them read.
class InboxScreen extends ConsumerStatefulWidget {
  const InboxScreen({super.key});

  @override
  ConsumerState<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends ConsumerState<InboxScreen> {
  var _newsOnly = false;

  /// What was new in this visit, which stays marked until the page is left.
  final _fresh = <String>{};

  /// Swiped away, until the store has caught up.
  final _gone = <String>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_bringUp()));
  }

  /// What was due or kept since the app last looked, then what the server has.
  Future<void> _bringUp() async {
    final db = ref.read(databaseProvider);
    final now = ref.read(clockProvider)();
    final reminders = ref.read(reminderServiceProvider);
    final remote = ref.read(remoteAppProvider.notifier);
    var allowed = false;
    try {
      allowed = await reminders.isAllowed();
    } on PlatformException {
      // Then none of the planned ones counts as shown, for now.
    } on MissingPluginException {
      // As above.
    }
    if (allowed) await collectDue(db, now, allowed: true);
    await storeMessages(
      db,
      (await readRemote(db)).at(now),
      platform: isIOS ? 'ios' : 'android',
      version: appVersion,
      now: now,
    );
    if (mounted) await remote.refresh();
  }

  Future<void> _change(Inbox Function(Inbox) change) =>
      updateInbox(ref.read(databaseProvider), change);

  void _remove(List<InboxLine> lines) {
    final l10n = AppLocalizations.of(context);
    final db = ref.read(databaseProvider);
    final clock = ref.read(clockProvider);
    final entries = [for (final line in lines) ...line.entries];
    final ids = {for (final e in entries) e.id};
    setState(() => _gone.addAll(ids));
    unawaited(_change((inbox) => removeFromInbox(inbox, ids)));
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.inboxDeleted),
          // One with an action would stay until it is dealt with.
          persist: false,
          action: SnackBarAction(
            label: l10n.undo,
            onPressed: () {
              if (mounted) setState(() => _gone.removeAll(ids));
              unawaited(
                updateInbox(
                  db,
                  (inbox) => restoreToInbox(inbox, entries, clock()),
                ),
              );
            },
          ),
        ),
      );
  }

  Future<void> _clear() async {
    final l10n = AppLocalizations.of(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.inboxClearAsk),
        content: Text(l10n.inboxClearNote),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.inboxClearYes),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    await _change(
      (inbox) => removeFromInbox(inbox, {for (final e in inbox.entries) e.id}),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final stored = ref.watch(inboxProvider);
    final all = [
      for (final line in ref.watch(inboxLinesProvider))
        if (!_gone.containsAll(line.ids)) line,
    ];
    final unread = {
      for (final line in all)
        for (final e in line.entries)
          if (!e.read) e.id,
    };
    if (unread.isNotEmpty) {
      _fresh.addAll(unread);
      final now = ref.read(clockProvider)();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_change((inbox) => markInboxRead(inbox, now)));
      });
    }
    final lines = [
      for (final line in all)
        if (!_newsOnly || line.kind.isNews) line,
    ];

    final today = ref.watch(nowProvider);
    final todayKey = dayKey(today);
    final yesterdayKey = dayKey(
      DateTime(today.year, today.month, today.day - 1),
    );
    final items = <Widget>[];
    String? section;
    for (final line in lines) {
      final key = dayKey(line.at.toLocal());
      final next = key == todayKey
          ? l10n.today
          : key == yesterdayKey
          ? l10n.inboxYesterday
          : l10n.inboxOlder;
      if (next != section) {
        section = next;
        items.add(
          Padding(
            padding: const EdgeInsetsDirectional.only(top: 8),
            child: SectionHeader(next),
          ),
        );
      }
      items.add(
        Padding(
          key: ValueKey(line.newest.id),
          padding: const EdgeInsetsDirectional.only(top: 8),
          child: _Line(
            line,
            fresh: line.entries.any((e) => _fresh.contains(e.id)),
            older: next == l10n.inboxOlder,
            onRemove: () => _remove([line]),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.inboxTitle)),
      body: SafeArea(
        child: !stored.hasValue
            ? const SizedBox.shrink()
            : ListView(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.screenMargin,
                  8,
                  AppSpacing.screenMargin,
                  24,
                ),
                children: [
                  if (all.isNotEmpty)
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: AppSpacing.unit,
                        runSpacing: AppSpacing.unit,
                        children: [
                          Wrap(
                            spacing: AppSpacing.unit,
                            runSpacing: AppSpacing.unit,
                            children: [
                              for (final (news, label) in [
                                (false, l10n.inboxAll),
                                (true, l10n.inboxNews),
                              ])
                                ChoiceChip(
                                  label: Text(label),
                                  selected: _newsOnly == news,
                                  onSelected: (_) =>
                                      setState(() => _newsOnly = news),
                                ),
                            ],
                          ),
                          TextButton(
                            onPressed: () => unawaited(_clear()),
                            child: Text(l10n.inboxClear),
                          ),
                        ],
                      ),
                    ),
                  if (lines.isEmpty) _Empty(newsOnly: all.isNotEmpty),
                  ...items,
                ],
              ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.newsOnly});

  /// There are notifications, but no news among them.
  final bool newsOnly;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 48),
      child: Column(
        children: [
          const ExcludeSemantics(
            child: Medallion(size: 144, child: Icon(AppIcons.inbox, size: 48)),
          ),
          const SizedBox(height: 16),
          Text(
            newsOnly ? l10n.inboxNoNews : l10n.inboxEmpty,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (!newsOnly) ...[
            const SizedBox(height: 8),
            Text(l10n.inboxEmptyNote, textAlign: TextAlign.center),
          ],
        ],
      ),
    );
  }
}

class _Line extends ConsumerWidget {
  const _Line(
    this.line, {
    required this.fresh,
    required this.older,
    required this.onRemove,
  });

  final InboxLine line;
  final bool fresh;

  /// Then the day is said with the time.
  final bool older;
  final VoidCallback onRemove;

  static final _arabic = RegExp(r'[\u0600-\u06FF]');

  static TextDirection _directionOf(String text) =>
      _arabic.hasMatch(text) ? TextDirection.rtl : TextDirection.ltr;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    final settings = ref.watch(settingsProvider);
    final entry = line.newest;
    final owner = entry.kind == InboxKind.message;
    final english =
        Localizations.localeOf(context).languageCode == 'en' &&
        entry.titleEn != null;
    final own = english ? entry.titleEn! : entry.title;
    final words = english ? entry.bodyEn ?? '' : entry.body;
    // A group says what it holds, and under it the newest of them.
    final grouped = line.count > 1;
    final title = grouped
        ? l10n.inboxGroup(_groupName(l10n), settings.number(line.count))
        : own;
    final body = grouped ? own : words;
    final time = [
      if (older) l10n.date(entry.at.toLocal(), settings),
      l10n.timeOf(entry.at.toLocal(), settings),
    ].join('  ·  ');

    final target = NotificationTarget.parse(entry.payload);
    // A message that only says something has nowhere to lead.
    final opens =
        target != null && !(target is MessageTarget && target.action == null);
    void open() => ref.read(linkOpenerProvider).open(target!);

    final card = AppCard(
      onTap: opens ? open : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconTile(_iconOf(entry.kind), size: 40, selected: owner),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title,
                  style: theme.titleMedium,
                  textDirection: _directionOf(title),
                  textAlign: TextAlign.start,
                ),
                if (body.isNotEmpty)
                  Text(
                    body,
                    // The words of the owner are read here in whole.
                    maxLines: owner ? null : 2,
                    overflow: owner ? null : TextOverflow.ellipsis,
                    style: theme.bodyMedium,
                    textDirection: _directionOf(body),
                  ),
                if (entry.source.isNotEmpty)
                  Text(
                    entry.source,
                    style: theme.bodySmall,
                    textDirection: _directionOf(entry.source),
                  ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(child: Text(time, style: theme.bodySmall)),
                    if (fresh)
                      Text(
                        l10n.inboxUnread,
                        style: theme.labelMedium?.copyWith(color: colors.gold),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return Dismissible(
      key: ValueKey(entry.id),
      onDismissed: (_) => onRemove(),
      background: const _Behind(AlignmentDirectional.centerStart),
      secondaryBackground: const _Behind(AlignmentDirectional.centerEnd),
      // A screen reader cannot swipe.
      child: Semantics(
        container: true,
        customSemanticsActions: {
          CustomSemanticsAction(label: l10n.inboxDelete): onRemove,
        },
        child: owner
            ? DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  border: Border.all(color: colors.gold),
                  borderRadius: BorderRadius.circular(AppRadius.large),
                ),
                child: card,
              )
            : card,
      ),
    );
  }

  String _groupName(AppLocalizations l10n) => switch (line.kind) {
    InboxKind.prayer => l10n.inboxGroupPrayer,
    InboxKind.wird => l10n.inboxGroupWird,
    InboxKind.afterPrayer => l10n.inboxGroupAfterPrayer,
    InboxKind.dhikr => l10n.inboxGroupDhikr,
    InboxKind.season => l10n.inboxGroupSeason,
    _ => l10n.inboxGroupOther,
  };

  static IconData _iconOf(InboxKind kind) => switch (kind) {
    InboxKind.message => AppIcons.ownerMessage,
    InboxKind.library => AppIcons.libraryNews,
    InboxKind.prayer => AppIcons.prayer,
    InboxKind.wird => AppIcons.bell,
    InboxKind.afterPrayer => AppIcons.mosque,
    InboxKind.season => AppIcons.calendar,
    InboxKind.review => AppIcons.memorize,
    InboxKind.khatma || InboxKind.quran => AppIcons.quran,
    InboxKind.share => AppIcons.image,
    InboxKind.note => AppIcons.note,
    InboxKind.dhikr => AppIcons.dhikr,
    InboxKind.reminder => AppIcons.clock,
  };
}

/// What shows behind a line that is swiped away.
class _Behind extends StatelessWidget {
  const _Behind(this.alignment);

  final AlignmentDirectional alignment;

  @override
  Widget build(BuildContext context) => Align(
    alignment: alignment,
    child: Padding(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 16),
      child: Icon(AppIcons.trash, color: context.colors.gold),
    ),
  );
}
