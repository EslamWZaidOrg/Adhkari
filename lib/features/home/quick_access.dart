import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/features/home/layout.dart';
import 'package:material_ui/material_ui.dart';

class Shortcut {
  const Shortcut({
    required this.icon,
    required this.label,
    this.glyph,
    this.note,
    this.onTap,
  });

  final IconData icon;
  final String label;

  /// Drawn in place of [icon]. See [IconTile.glyph].
  final Widget? glyph;
  final String? note;

  /// Null for what is not there yet.
  final VoidCallback? onTap;
}

/// Compact cards in two columns. One column when the screen is narrow, the
/// text is large or [large] asks for bigger cards.
class ShortcutGrid extends StatelessWidget {
  const ShortcutGrid(this.shortcuts, {this.large = false, super.key});

  final List<Shortcut> shortcuts;
  final bool large;

  static const _gap = 12.0;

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

  final Shortcut shortcut;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    final note = shortcut.note;
    return AppCard(
      onTap: shortcut.onTap,
      padding: EdgeInsetsDirectional.all(large ? 16 : 12),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: large ? 56 : 40),
        child: Row(
          children: [
            IconTile(
              shortcut.icon,
              glyph: shortcut.glyph,
              size: large ? 52 : 40,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    shortcut.label,
                    style: (large ? theme.titleMedium : theme.titleSmall)
                        ?.copyWith(
                          color: shortcut.onTap == null
                              ? colors.textSecondary
                              : null,
                        ),
                  ),
                  if (note != null) Text(note, style: theme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
