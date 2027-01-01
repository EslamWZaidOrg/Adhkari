import 'package:adhkari/app/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// A button at the top of a screen that says what it does: an icon and a word.
/// Where there is no room for it beside the title (large text, a narrow
/// phone), the screen gives it a line of its own.
class TopAction extends StatelessWidget {
  const TopAction({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.tooltip,
    this.color,
    this.badge,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  /// A fuller name, when the word is short.
  final String? tooltip;

  /// Of the icon, where it says a state.
  final Color? color;

  /// After the word, such as a count.
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    final button = OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.square(AppSpacing.minTouchTarget),
        padding: const EdgeInsetsDirectional.symmetric(horizontal: 12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: AppIconSize.inline,
            color: color ?? context.colors.gold,
          ),
          const SizedBox(width: 6),
          Flexible(child: Text(label)),
          if (badge case final badge?) ...[const SizedBox(width: 6), badge],
        ],
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip, child: button);
  }
}
