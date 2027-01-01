import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/quran_providers.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/listen/listen_actions.dart';
import 'package:adhkari/features/memorize/memorize_range.dart';
import 'package:adhkari/features/quran/quran_labels.dart';
import 'package:adhkari/features/quran/tafsir_sheet.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The verse that was tapped.
class QuranVerse {
  const QuranVerse(this.quran, this.ref, {this.goTo});

  final QuranText quran;
  final VerseRef ref;

  /// Moves the reader to another verse, to look at it.
  final ValueChanged<VerseRef>? goTo;

  Surah get surah => quran.surah(ref.surah);
  String get text => quran.verse(ref);
}

/// One row of the sheet of a verse. It sits in the sheet of the root
/// navigator, so it closes it with `Navigator.pop`.
typedef VerseActionBuilder = Widget Function(QuranVerse verse);

/// The actions of a verse, in their order. Tafsir, listening and memorizing
/// add theirs here.
final verseActionsProvider = Provider<List<VerseActionBuilder>>(
  (ref) => const [
    _BookmarkAction.new,
    _TafsirAction.new,
    ListenVerseAction.new,
    MemorizeVerseAction.new,
    _CopyAction.new,
    _ShareAction.new,
  ],
);

/// The sheet of a verse: its place and every action.
class VerseSheet extends ConsumerWidget {
  const VerseSheet(this.verse, {super.key});

  final QuranVerse verse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);
    final meta = verse.quran.meta;
    final facts = [
      if (meta != null) ...[
        l10n.quranPage(settings.number(meta.pageOf(verse.ref))),
        l10n.quranJuzName(settings.number(meta.juzOf(verse.ref))),
        if (meta.sajdas.contains(verse.ref)) l10n.quranSajda,
      ],
    ];
    return SingleChildScrollView(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.screenMargin,
        0,
        AppSpacing.screenMargin,
        AppSpacing.unit * 3,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.verseIn(settings, verse.quran, verse.ref),
              style: theme.titleMedium,
            ),
          ),
          if (facts.isNotEmpty) Text(facts.join(' · '), style: theme.bodySmall),
          const SizedBox(height: AppSpacing.unit),
          for (final build in ref.watch(verseActionsProvider)) build(verse),
        ],
      ),
    );
  }
}

class _BookmarkAction extends ConsumerWidget {
  const _BookmarkAction(this.verse);

  final QuranVerse verse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final marks = ref.watch(quranBookmarksProvider).value ?? const [];
    final mark = marks
        .where((m) => m.surah == verse.ref.surah && m.ayah == verse.ref.ayah)
        .firstOrNull;

    void set(BookmarkColor color) {
      final db = ref.read(databaseProvider);
      final VerseRef(:surah, :ayah) = verse.ref;
      // The color it has takes the bookmark off.
      (mark?.color == color.index
              ? db.removeQuranBookmark(surah, ayah)
              : db.setQuranBookmark(
                  surah,
                  ayah,
                  color: color.index,
                  now: ref.read(clockProvider)(),
                  note: mark?.note,
                ))
          .ignore();
    }

    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.unit),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.quranBookmark,
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: AppSpacing.unit / 2),
          Wrap(
            spacing: AppSpacing.unit,
            runSpacing: AppSpacing.unit / 2,
            children: [
              for (final color in BookmarkColor.values)
                ChoiceChip(
                  showCheckmark: false,
                  avatar: Icon(
                    mark?.color == color.index
                        ? AppIcons.savedFill
                        : AppIcons.saved,
                    color: color.of(context),
                  ),
                  label: Text(color.label(l10n)),
                  selected: mark?.color == color.index,
                  onSelected: (_) => set(color),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The verse as stored, then where it is.
String _citation(
  AppLocalizations l10n,
  AppSettings settings,
  QuranVerse verse,
) =>
    '${verse.text}\n\n'
    '${l10n.quranCitation(surahTitle(settings, verse.surah.name, verse.surah.latinName), settings.number(verse.ref.ayah))}';

class _TafsirAction extends ConsumerWidget {
  const _TafsirAction(this.verse);

  final QuranVerse verse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final quran = verse.quran;

    TafsirVerse of(VerseRef at) {
      final surah = quran.surah(at.surah);
      return (
        surah: at.surah,
        ayah: at.ayah,
        surahName: surahTitle(settings, surah.name, surah.latinName),
        verseText: quran.verse(at),
      );
    }

    return NavRow(
      icon: AppIcons.sources,
      title: l10n.quranTafsir,
      trailing: const SizedBox.shrink(),
      onTap: () {
        // The tafsir takes the place of this sheet.
        final navigator = Navigator.of(context)..pop();
        final first = of(verse.ref);
        showTafsir(
          navigator.context,
          surah: first.surah,
          ayah: first.ayah,
          surahName: first.surahName,
          verseText: first.verseText,
          neighbor: (surah, ayah, step) {
            final index = quran.indexOf(VerseRef(surah, ayah)) + step;
            return index < 0 || index >= quran.length
                ? null
                : of(quran.refAt(index));
          },
          onVerse: (surah, ayah) => verse.goTo?.call(VerseRef(surah, ayah)),
        ).ignore();
      },
    );
  }
}

class _CopyAction extends ConsumerStatefulWidget {
  const _CopyAction(this.verse);

  final QuranVerse verse;

  @override
  ConsumerState<_CopyAction> createState() => _CopyActionState();
}

class _CopyActionState extends ConsumerState<_CopyAction> {
  bool _copied = false;

  /// The label changes in place: a snack bar would hide behind the sheet.
  Future<void> _copy() async {
    final text = _citation(
      AppLocalizations.of(context),
      ref.read(settingsProvider),
      widget.verse,
    );
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      liveRegion: _copied,
      child: NavRow(
        icon: _copied ? AppIcons.check : AppIcons.copy,
        title: _copied ? l10n.quranCopied : l10n.quranCopy,
        trailing: const SizedBox.shrink(),
        onTap: () => unawaited(_copy()),
      ),
    );
  }
}

class _ShareAction extends ConsumerWidget {
  const _ShareAction(this.verse);

  final QuranVerse verse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return NavRow(
      icon: AppIcons.share,
      title: l10n.quranShare,
      trailing: const SizedBox.shrink(),
      onTap: () => ref
          .read(platformProvider)
          .shareText(_citation(l10n, ref.read(settingsProvider), verse))
          .ignore(),
    );
  }
}
