import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/features/online_library/library_state.dart';
import 'package:adhkari/features/share/share_sheet.dart';
import 'package:adhkari/features/stats/popular.dart';
import 'package:adhkari/features/stats/usage_counts.dart';
import 'package:adhkari/features/suggestions/suggestion_labels.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// What people share most, to send on with one tap. Nothing while nothing is
/// known.
class PopularCard extends ConsumerWidget {
  const PopularCard({super.key});

  static const count = 3;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final ids = ref.watch(popularProvider).value ?? const [];
    if (ids.isEmpty) return const SizedBox.shrink();
    final content = ref.watch(contentProvider);
    final library = {
      for (final item in ref.watch(libraryHomeProvider).items)
        librarySharedId(item.id): item,
    };
    final rows = <Widget>[];
    for (final id in ids) {
      if (rows.length == count) break;
      // Only what this build shows: an id it does not know is left out.
      if (content.byId(id) case final dhikr?) {
        rows.add(
          NavRow(
            icon: AppIcons.share,
            title: l10n.kindName(dhikr),
            subtitle: dhikr.text,
            subtitleMaxLines: 2,
            onTap: () => showShareSheet(context, dhikr),
          ),
        );
      } else if (library[id] case final item?) {
        rows.add(
          NavRow(
            icon: AppIcons.image,
            title: item.title,
            onTap: () =>
                context.push(AppRoutes.onlineItem(item.id), extra: item),
          ),
        );
      }
    }
    if (rows.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(l10n.popularTitle),
          const SizedBox(height: 4),
          ListGroup(children: rows),
        ],
      ),
    );
  }
}
