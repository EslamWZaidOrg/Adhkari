import 'package:adhkari/app/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// An icon over a short label: the secondary actions of the reading screens.
/// Put it in a row inside an [Expanded].
class QuietAction extends StatelessWidget {
  const QuietAction({
    required this.icon,
    required this.label,
    this.onPressed,
    this.iconDirection,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  /// Mirrors a directional icon against the language of the app.
  final TextDirection? iconDirection;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: colors.textSecondary,
        disabledForegroundColor: colors.textMuted,
        minimumSize: const Size.square(AppSpacing.minTouchTarget),
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.unit / 2,
          vertical: AppSpacing.unit / 2,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: AppIconSize.normal, textDirection: iconDirection),
          const SizedBox(height: 2),
          // Limited like the labels of a navigation bar, to leave room to
          // read.
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.5,
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: onPressed == null
                    ? colors.textMuted
                    : colors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
