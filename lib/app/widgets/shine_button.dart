import 'package:adhkari/app/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The one gold button that catches the eye: a gradient with a soft glow, over
/// which a light passes a few times and then rests. No endless motion, and none
/// at all when the phone asks for none.
class ShineButton extends StatefulWidget {
  const ShineButton({
    required this.onPressed,
    required this.icon,
    required this.label,
    super.key,
  });

  final VoidCallback onPressed;
  final IconData icon;
  final String label;

  @override
  State<ShineButton> createState() => _ShineButtonState();
}

class _ShineButtonState extends State<ShineButton>
    with SingleTickerProviderStateMixin {
  static const _passes = 4;

  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200) * _passes,
  );
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else if (!_started) {
      _started = true;
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    const radius = BorderRadius.all(Radius.circular(100));
    final middle = Color.lerp(colors.gold, colors.goldBright, 0.55)!;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [colors.gold, middle, colors.gold],
        ),
        boxShadow: [
          BoxShadow(
            color: colors.goldBright.withValues(alpha: 0.45),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: CustomPaint(
          foregroundPainter: _Shine(_controller, _passes),
          child: FilledButton.icon(
            onPressed: widget.onPressed,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.transparent,
              shadowColor: Colors.transparent,
              foregroundColor: colors.onGold,
              shape: const StadiumBorder(),
              minimumSize: const Size(0, AppSpacing.minTouchTarget),
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 24,
                vertical: 8,
              ),
            ),
            icon: Icon(widget.icon, size: AppIconSize.inline),
            label: Text(widget.label, textAlign: TextAlign.center),
          ),
        ),
      ),
    );
  }
}

/// A slanted band of light crossing the button, once in each pass.
class _Shine extends CustomPainter {
  _Shine(this.animation, this.passes) : super(repaint: animation);

  final Animation<double> animation;
  final int passes;

  @override
  void paint(Canvas canvas, Size size) {
    if (animation.value >= 1) return;
    // The light crosses in the first half of a pass and waits in the second.
    final t = (animation.value * passes) % 1 * 2;
    if (t <= 0 || t >= 1) return;
    final band = size.width * 0.35;
    final left = -band + (size.width + band) * Curves.easeInOut.transform(t);
    final rect = Rect.fromLTWH(left, -size.height, band, size.height * 3);
    canvas
      ..save()
      ..translate(rect.center.dx, size.height / 2)
      ..rotate(0.35)
      ..translate(-rect.center.dx, -size.height / 2)
      ..drawRect(
        rect,
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0x00FFFFFF), Color(0x80FFFFFF), Color(0x00FFFFFF)],
          ).createShader(rect),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_Shine old) => old.animation != animation;
}
