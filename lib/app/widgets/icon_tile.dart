import 'package:adhkari/app/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// A gold icon in a rounded square. It is decoration: the text beside it says
/// what it means.
class IconTile extends StatelessWidget {
  const IconTile(this.icon, {this.selected = false, this.size = 44, super.key});

  final IconData icon;

  /// A gold edge and a gold tint.
  final bool selected;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ExcludeSemantics(
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : AppMotion.standard,
        curve: AppMotion.curve,
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: selected ? colors.gold.withValues(alpha: 0.14) : null,
          border: Border.all(
            color: selected ? colors.gold : colors.border,
            width: selected ? 1.5 : 1,
          ),
          borderRadius: BorderRadius.circular(AppRadius.small),
        ),
        child: Icon(icon, size: size / 2, color: colors.gold),
      ),
    );
  }
}
