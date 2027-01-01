import 'package:adhkari/app/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// An icon over one short word, in the line of the actions of a verse.
class VerseButton extends StatelessWidget {
  const VerseButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.color,
    this.selected,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  /// Of the icon; gold without one.
  final Color? color;

  /// For a button that stays pressed.
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.small);
    final on = selected ?? false;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onPressed,
          borderRadius: radius,
          child: Container(
            constraints: const BoxConstraints(minHeight: 64),
            decoration: BoxDecoration(
              color: on ? context.colors.gold.withValues(alpha: 0.12) : null,
              // The edge tells the pressed one apart without color too.
              border: Border.all(
                color: on ? context.colors.gold : context.colors.border,
              ),
              borderRadius: radius,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: color ?? context.colors.gold),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Buttons of one width on one line, on more lines only when large text leaves
/// no room for their words.
class VerseButtonLine extends StatelessWidget {
  const VerseButtonLine(this.buttons, {super.key});

  final List<Widget> buttons;

  static const _gap = 4.0;
  static const _narrowest = 50.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final room = constraints.maxWidth + _gap;
      final fit = (room / (_narrowest * scale + _gap)).floor();
      final perLine = fit.clamp(2, buttons.length);
      // A little less, so that rounding never wraps the last one.
      final width = (room / perLine - _gap).floorToDouble();
      return Wrap(
        spacing: _gap,
        runSpacing: _gap,
        children: [
          for (final button in buttons) SizedBox(width: width, child: button),
        ],
      );
    },
  );
}
