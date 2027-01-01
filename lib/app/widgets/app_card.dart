import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/geometric_pattern.dart';
import 'package:material_ui/material_ui.dart';

enum AppCardVariant {
  /// Surface color with a hairline border.
  plain,

  /// Gradient, soft shadow and a faint pattern: one per screen.
  hero,

  /// A border only, over whatever is behind.
  outlined,
}

/// The only card of the app. Never put one inside another.
class AppCard extends StatelessWidget {
  const AppCard({
    required this.child,
    this.onTap,
    this.padding = const EdgeInsetsDirectional.all(AppSpacing.card),
    this.variant = AppCardVariant.plain,
    this.pattern = true,
    this.gradient,
    super.key,
  });

  final Widget child;

  /// Makes the whole card a button.
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final AppCardVariant variant;

  /// Whether a [AppCardVariant.hero] card draws its pattern.
  final bool pattern;

  /// In place of the gradient of a [AppCardVariant.hero] card.
  final Gradient? gradient;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final hero = variant == AppCardVariant.hero;
    final radius = BorderRadius.circular(AppRadius.large);

    Widget content = Padding(padding: padding, child: child);
    if (hero && pattern) content = GeometricPattern(child: content);
    if (onTap != null) {
      content = Semantics(
        container: true,
        button: true,
        child: InkWell(onTap: onTap, borderRadius: radius, child: content),
      );
    }

    final card = Material(
      type: MaterialType.transparency,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          color: variant == AppCardVariant.plain ? colors.surface : null,
          gradient: hero ? gradient ?? colors.heroGradient : null,
          border: Border.all(color: colors.border),
          borderRadius: radius,
        ),
        child: content,
      ),
    );
    if (!hero) return card;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: colors.softShadow,
      ),
      child: card,
    );
  }
}
