import 'package:adhkari/app/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// A gold icon in a rounded square with a warm tint. It is decoration: the text
/// beside it says what it means.
class IconTile extends StatelessWidget {
  const IconTile(
    this.icon, {
    this.glyph,
    this.selected = false,
    this.size = 44,
    super.key,
  });

  final IconData icon;

  /// Drawn in place of [icon], for what the icon font does not have. It takes
  /// its size and color from the [IconTheme].
  final Widget? glyph;

  /// A full gold edge and a stronger tint.
  final bool selected;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    // The light theme's gold is dark, so its tint stays lighter.
    final light = Theme.of(context).brightness == Brightness.light;
    final strength = light ? 0.8 : 1.0;
    Color tint(double alpha) =>
        colors.goldBright.withValues(alpha: alpha * strength);
    return ExcludeSemantics(
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : AppMotion.standard,
        curve: AppMotion.curve,
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: selected
                ? [tint(0.34), tint(0.18)]
                : [tint(0.18), tint(0.05)],
          ),
          border: Border.all(
            color: selected ? colors.gold : colors.gold.withValues(alpha: 0.28),
            width: selected ? 1.5 : 1,
          ),
          borderRadius: BorderRadius.circular(size * 0.3),
        ),
        child: IconTheme.merge(
          data: IconThemeData(size: size * 0.55, color: colors.gold),
          child: glyph ?? Icon(icon),
        ),
      ),
    );
  }
}
