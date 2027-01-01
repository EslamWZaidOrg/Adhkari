import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/icon_tile.dart';
import 'package:material_ui/material_ui.dart';

/// A row that leads somewhere, inside a `ListGroup` or alone.
class NavRow extends StatelessWidget {
  const NavRow({
    required this.title,
    this.icon,
    this.leading,
    this.subtitle,
    this.subtitleMaxLines,
    this.trailing,
    this.onTap,
    super.key,
  });

  final IconData? icon;

  /// In place of the tile of [icon], such as a picture.
  final Widget? leading;
  final String title;
  final String? subtitle;

  /// The rest is cut off with dots.
  final int? subtitleMaxLines;

  /// Replaces the arrow that is shown when [onTap] is set.
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context).textTheme;
    final icon = this.icon;
    final subtitle = this.subtitle;
    final end =
        trailing ??
        (onTap == null
            ? null
            : Icon(
                AppIcons.next,
                size: AppIconSize.inline,
                color: colors.textMuted,
              ));
    return Semantics(
      container: true,
      button: onTap != null,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.card,
              vertical: 6,
            ),
            child: Row(
              children: [
                if (leading case final leading?) ...[
                  leading,
                  const SizedBox(width: 12),
                ] else if (icon != null) ...[
                  IconTile(icon, size: 36),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: theme.bodyLarge),
                      if (subtitle != null)
                        Text(
                          subtitle,
                          style: theme.bodySmall,
                          maxLines: subtitleMaxLines,
                          overflow: subtitleMaxLines == null
                              ? null
                              : TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                if (end != null) ...[
                  const SizedBox(width: AppSpacing.unit),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 112),
                    child: end,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
