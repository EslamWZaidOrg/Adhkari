/// The marks that were put on verses.
library;

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/quran_providers.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/library/library_screen.dart' show EmptyNote;
import 'package:adhkari/features/quran/quran_labels.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class QuranMarksScreen extends ConsumerWidget {
  const QuranMarksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final loaded = ref.watch(quranProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.quranBookmarks)),
      body: switch (loaded) {
        AsyncData(value: final quran) => CustomScrollView(
          slivers: [
            SliverPadding(
              padding: EdgeInsetsDirectional.fromSTEB(
                AppSpacing.screenMargin,
                8,
                AppSpacing.screenMargin,
                16 + MediaQuery.paddingOf(context).bottom,
              ),
              sliver: _Bookmarks(quran),
            ),
          ],
        ),
        AsyncError() => EmptyNote(l10n.quranLoadError, icon: AppIcons.warning),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _Bookmarks extends ConsumerWidget {
  const _Bookmarks(this.quran);

  final QuranText quran;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final marks =
        ref.watch(quranBookmarksProvider).value ?? const <QuranBookmark>[];
    if (marks.isEmpty) {
      return SliverToBoxAdapter(
        child: EmptyNote(l10n.quranNoBookmarks, icon: AppIcons.saved),
      );
    }
    return SliverList.builder(
      itemCount: marks.length,
      itemBuilder: (context, i) {
        final mark = marks[i];
        final verse = VerseRef(mark.surah, mark.ayah);
        final color = BookmarkColor.at(mark.color);
        return Row(
          children: [
            ExcludeSemantics(
              child: Icon(AppIcons.savedFill, color: color.of(context)),
            ),
            Expanded(
              child: NavRow(
                title: l10n.verseIn(settings, quran, verse),
                subtitle: [
                  l10n.quranBookmarked(color.label(l10n)),
                  ?mark.note,
                ].join(' · '),
                trailing: const SizedBox.shrink(),
                onTap: () =>
                    context.push(AppRoutes.quranRead(verse, visit: true)),
              ),
            ),
            IconButton(
              tooltip: l10n.quranRemoveBookmark,
              icon: const Icon(AppIcons.trash),
              onPressed: () => ref
                  .read(databaseProvider)
                  .removeQuranBookmark(mark.surah, mark.ayah)
                  .ignore(),
            ),
          ],
        );
      },
    );
  }
}
