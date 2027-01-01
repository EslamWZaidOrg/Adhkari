import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/features/home/layout.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// A way from the home screen to something that is not a wird and not a tab:
/// the wirds have their rings under "today", the tabs are in the dock.
class HomeShortcut {
  const HomeShortcut(this.icon, this.label, this.open, {this.shown});

  final IconData icon;
  final String Function(AppLocalizations) label;
  final void Function(BuildContext) open;

  /// Whether there is something to open. Null means always.
  final bool Function(ContentLibrary)? shown;
}

/// The shortcuts in their order: one entry for each.
final homeShortcuts = <HomeShortcut>[
  HomeShortcut(
    AppIcons.myWird,
    (l10n) => l10n.myWird,
    (context) => context.push(AppRoutes.myWird),
  ),
  HomeShortcut(
    AppIcons.saved,
    (l10n) => l10n.savedTitle,
    (context) => context.push(AppRoutes.saved),
  ),
  _chapter(Chapter.best),
  _chapter(Chapter.quranDuas),
  HomeShortcut(
    AppIcons.calendar,
    (l10n) => l10n.yourDays,
    (context) => context.push(AppRoutes.progress),
  ),
];

HomeShortcut _chapter(Chapter chapter) => HomeShortcut(
  AppIcons.chapter(chapter),
  (l10n) => switch (chapter) {
    Chapter.best => l10n.chapterBest,
    _ => l10n.chapterQuranDuas,
  },
  (context) => context.push(AppRoutes.chapter(chapter)),
  shown: (content) => content.inChapter(chapter).isNotEmpty,
);

/// Compact cards in two columns. One column when the screen is narrow, the
/// text is large or [large] asks for bigger cards.
class ShortcutGrid extends StatelessWidget {
  const ShortcutGrid(this.shortcuts, {this.large = false, super.key});

  final List<HomeShortcut> shortcuts;
  final bool large;

  static const _gap = AppSpacing.unit;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns =
            large || hasLargeText(context) || constraints.maxWidth < 300
            ? 1
            : 2;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < shortcuts.length; i += columns) ...[
              if (i > 0) const SizedBox(height: _gap),
              // The last card of an odd number takes the whole row.
              if (columns == 1 || i + 1 == shortcuts.length)
                _Card(shortcuts[i], large: large)
              else
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: _Card(shortcuts[i])),
                      const SizedBox(width: _gap),
                      Expanded(child: _Card(shortcuts[i + 1])),
                    ],
                  ),
                ),
            ],
          ],
        );
      },
    );
  }
}

class _Card extends StatelessWidget {
  const _Card(this.shortcut, {this.large = false});

  final HomeShortcut shortcut;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return AppCard(
      onTap: () => shortcut.open(context),
      padding: EdgeInsetsDirectional.all(large ? 16 : 8),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: large ? 56 : AppSpacing.unit * 4,
        ),
        child: Row(
          children: [
            IconTile(shortcut.icon, size: large ? 52 : 36),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                shortcut.label(AppLocalizations.of(context)),
                style: large ? theme.titleMedium : theme.titleSmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
