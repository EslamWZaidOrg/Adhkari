import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/library_api.dart';
import 'package:adhkari/features/online_library/library_state.dart';
import 'package:adhkari/features/share/share_sheet.dart';
import 'package:adhkari/features/stats/popular.dart';
import 'package:adhkari/features/stats/usage_counts.dart';
import 'package:adhkari/features/suggestions/suggestion_labels.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// What people share most, and what the owner picked, to send on with one
/// tap. The two are kept apart: a pick that was not counted among the first is
/// never called the most shared. Nothing while there is neither.
class PopularCard extends ConsumerWidget {
  const PopularCard({super.key});

  static const count = 3;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final board = ref.watch(popularBoardProvider).value;
    if (board == null || (board.ids.isEmpty && board.pinned.isEmpty)) {
      return const SizedBox.shrink();
    }
    final content = ref.watch(contentProvider);
    final hasLibrary = ref.watch(libraryBaseProvider) != null;
    final library = {
      for (final item in ref.watch(libraryHomeProvider).items)
        librarySharedId(item.id): item,
    };

    /// Only what this build shows: an id it does not know gives no row.
    Widget? row(String id, [String? title]) {
      if (content.byId(id) case final dhikr?) {
        return NavRow(
          icon: AppIcons.share,
          title: l10n.kindName(dhikr),
          subtitle: dhikr.text,
          subtitleMaxLines: 2,
          onTap: () => showShareSheet(context, dhikr),
        );
      }
      if (library[id] case final item?) {
        return NavRow(
          icon: AppIcons.image,
          title: title ?? item.title,
          onTap: () => context.push(AppRoutes.onlineItem(item.id), extra: item),
        );
      }
      // A pick of the owner that the home screen has not loaded.
      final prefix = librarySharedId('');
      if (title == null || !hasLibrary || !id.startsWith(prefix)) return null;
      final itemId = id.substring(prefix.length);
      if (!isLibraryId(itemId)) return null;
      return NavRow(
        icon: AppIcons.image,
        title: title,
        onTap: () => context.push(AppRoutes.onlineItem(itemId)),
      );
    }

    final most = <String, Widget>{};
    for (final id in board.ids) {
      if (most.length == count) break;
      if (row(id) case final found?) most[id] = found;
    }
    final picks = [
      for (final pick in board.pinned)
        if (!most.containsKey(pick.id)) ?row(pick.id, pick.title),
    ].take(count).toList();
    final ownTitle = Localizations.localeOf(context).languageCode == 'ar'
        ? board.titleAr
        : board.titleEn;

    Widget section(String title, List<Widget> rows) => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.section),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title),
          ListGroup(children: rows),
        ],
      ),
    );

    if (most.isEmpty && picks.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (most.isNotEmpty)
          section(ownTitle ?? l10n.popularTitle, most.values.toList()),
        if (picks.isNotEmpty) section(l10n.popularPicks, picks),
      ],
    );
  }
}
