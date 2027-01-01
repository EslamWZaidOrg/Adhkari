import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/counter_button.dart';
import 'package:adhkari/features/dhikr/dhikr_actions.dart';
import 'package:adhkari/features/dhikr/dhikr_page.dart';
import 'package:adhkari/features/dhikr/dhikr_pager.dart';
import 'package:adhkari/features/dhikr/documentation_sheet.dart';
import 'package:adhkari/features/dhikr/favorite_button.dart';
import 'package:adhkari/features/dhikr/memorize_action.dart';
import 'package:adhkari/features/dhikr/quiet_action.dart';
import 'package:adhkari/features/my_wird/sender.dart';
import 'package:adhkari/features/share/share_sheet.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

export 'package:adhkari/features/dhikr/favorite_button.dart'
    show favoritesProvider;

/// One dhikr outside a session: read, count, save, memorize, share. Opened from
/// a [chapter], it turns through the adhkar of that chapter.
///
/// The counts live as long as the screen. Nothing of them is stored.
class DhikrScreen extends ConsumerStatefulWidget {
  const DhikrScreen(this.dhikr, {this.chapter, this.received, super.key});

  /// The dhikr of the route, which follows the page in view.
  final Dhikr dhikr;
  final Chapter? chapter;

  /// Set when someone sent this dhikr: the line that says so, and their number
  /// of times.
  final ({String line, int times})? received;

  @override
  ConsumerState<DhikrScreen> createState() => _DhikrScreenState();
}

class _DhikrScreenState extends ConsumerState<DhikrScreen> {
  /// Long enough to see the full ring before the page turns.
  static const _pause = Duration(milliseconds: 350);

  /// As in a session: taps right after a completed dhikr count nothing.
  static const _settleTime = Duration(milliseconds: 400);

  late List<Dhikr> _adhkar;
  late int _index;

  /// The chapter, when the dhikr really is one of it.
  Chapter? _chapter;
  final _counts = <String, int>{};
  Timer? _moveOn;
  Timer? _settling;

  Dhikr get _current => _adhkar[_index];

  int _timesOf(Dhikr dhikr) => widget.received?.times ?? dhikr.repeat;

  @override
  void initState() {
    super.initState();
    final chapter = widget.chapter;
    final siblings = chapter == null
        ? const <Dhikr>[]
        : ref.read(contentProvider).inChapter(chapter);
    final at = siblings.indexWhere((d) => d.id == widget.dhikr.id);
    _chapter = at < 0 ? null : chapter;
    _adhkar = at < 0 ? [widget.dhikr] : siblings;
    _index = at < 0 ? 0 : at;
  }

  @override
  void didUpdateWidget(DhikrScreen old) {
    super.didUpdateWidget(old);
    if (old.dhikr.id == widget.dhikr.id) return;
    final at = _adhkar.indexWhere((d) => d.id == widget.dhikr.id);
    if (at >= 0) _index = at;
  }

  @override
  void dispose() {
    _moveOn?.cancel();
    _settling?.cancel();
    super.dispose();
  }

  void _show(int index) {
    _moveOn?.cancel();
    if (index < 0 || index >= _adhkar.length || index == _index) return;
    setState(() => _index = index);
    // The route follows, keeping this screen and its counts.
    if (context.canPop()) {
      context.replace(AppRoutes.dhikr(_current.id, chapter: _chapter));
    }
  }

  void _count() {
    if (_settling?.isActive ?? false) return;
    final dhikr = _current;
    final count = _counts[dhikr.id] ?? 0;
    final hasNext = _index + 1 < _adhkar.length;
    if (count >= _timesOf(dhikr)) {
      if (hasNext) return _show(_index + 1);
      setState(() => _counts.remove(dhikr.id));
      return;
    }
    final completes = count + 1 >= _timesOf(dhikr);
    setState(() => _counts[dhikr.id] = count + 1);
    final settings = ref.read(settingsProvider);
    if (settings.haptics) {
      ref.read(platformProvider).vibrate(strong: completes).ignore();
    }
    if (!completes) return;
    _settling = Timer(_settleTime, () {});
    SemanticsService.sendAnnouncement(
      View.of(context),
      AppLocalizations.of(context).dhikrCompleted,
      TextDirection.rtl,
    ).ignore();
    if (!hasNext || !settings.autoAdvance) return;
    _moveOn = Timer(_pause, () {
      // Not behind a sheet, which is about the dhikr that was just read.
      if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
      _settling?.cancel();
      _settling = Timer(_settleTime, () {});
      _show(_index + 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final number = settings.number;
    final dhikr = _current;
    final count = _counts[dhikr.id] ?? 0;
    final times = _timesOf(dhikr);
    final complete = count >= times;
    final hasNext = _index + 1 < _adhkar.length;
    return Scaffold(
      appBar: AppBar(
        actionsPadding: const EdgeInsetsDirectional.only(end: AppSpacing.unit),
        actions: [
          // A hadith has its share button where the counter would be.
          if (dhikr.isCounted) ShareButton(dhikr),
          FavoriteButton(dhikr),
          IconButton(
            onPressed: () => showDocumentation(context, _current),
            tooltip: l10n.documentation,
            icon: const Icon(AppIcons.info),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            vertical: AppSpacing.unit,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!dhikr.isCounted)
                Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: AppSpacing.screenMargin,
                    vertical: AppSpacing.unit,
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => showShareSheet(context, dhikr),
                      icon: const Icon(AppIcons.share),
                      label: Text(l10n.share),
                    ),
                  ),
                )
              else ...[
                if (widget.received != null && complete)
                  ReplyOffer(read: {dhikr.id}),
                CounterButton(
                  subject: dhikr.id,
                  done: number(count),
                  total: number(times),
                  progress: count / times,
                  single: times == 1,
                  doneLabel: !complete
                      ? null
                      : hasNext
                      ? l10n.next
                      : l10n.readAgain,
                  onTap: _count,
                ),
              ],
              // A hadith is not counted: it is read once it is open.
              if (widget.received != null && !dhikr.isCounted)
                ReplyOffer(read: {dhikr.id}),
              if (_chapter != null)
                _Neighbours(
                  index: _index,
                  total: _adhkar.length,
                  onShow: _show,
                  counted: dhikr.isCounted,
                ),
            ],
          ),
        ),
      ),
      body: DhikrPager(
        count: _adhkar.length,
        index: _index,
        onSwiped: _show,
        onDrag: () => _moveOn?.cancel(),
        page: (context, i) => _page(context, _adhkar[i]),
      ),
    );
  }

  Widget _page(BuildContext context, Dhikr dhikr) {
    return DhikrPage(
      dhikr,
      key: ValueKey(dhikr.id),
      times: widget.received?.times,
      header: switch (widget.received) {
        final received? => Padding(
          padding: const EdgeInsetsDirectional.only(
            bottom: AppSpacing.unit * 2,
          ),
          child: Text(
            received.line,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(color: context.colors.gold),
          ),
        ),
        null => null,
      },
      footer: [
        const SizedBox(height: AppSpacing.unit * 2),
        const Divider(),
        const SizedBox(height: AppSpacing.unit),
        // Senior mode keeps to reading; the documentation sheet still offers
        // copy and share.
        if (!ref.watch(settingsProvider).seniorMode)
          DhikrActions(
            dhikr,
            leading: [if (dhikr.isCounted) MemorizeAction(dhikr)],
            share: dhikr.isCounted,
          ),
      ],
    );
  }
}

/// Previous and next, ordered like the pages in both languages.
class _Neighbours extends ConsumerWidget {
  const _Neighbours({
    required this.index,
    required this.total,
    required this.onShow,
    required this.counted,
  });

  /// Whether the pages are adhkar, and not hadiths.
  final bool counted;

  final int index;
  final int total;
  final ValueChanged<int> onShow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final number = ref.watch(settingsProvider).number;
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.unit,
      ),
      child: Row(
        textDirection: TextDirection.rtl,
        children: [
          Expanded(
            child: QuietAction(
              icon: AppIcons.previous,
              iconDirection: TextDirection.rtl,
              label: counted ? l10n.previousDhikr : l10n.previous,
              onPressed: index > 0 ? () => onShow(index - 1) : null,
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.unit,
            ),
            child: Text(
              l10n.progressOf(number(index + 1), number(total)),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          Expanded(
            child: QuietAction(
              icon: AppIcons.next,
              iconDirection: TextDirection.rtl,
              label: counted ? l10n.nextDhikr : l10n.next,
              onPressed: index + 1 < total ? () => onShow(index + 1) : null,
            ),
          ),
        ],
      ),
    );
  }
}
