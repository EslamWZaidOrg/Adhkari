import 'package:adhkari/app/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// One fade with a small rise when a screen opens. [index] is the place of the
/// item: each starts a little after the one before, and from the seventh on
/// they appear at once.
class AppEntrance extends StatefulWidget {
  const AppEntrance({required this.child, this.index = 0, super.key});

  static const maxItems = 6;
  static const stagger = Duration(milliseconds: 30);
  static const rise = 8.0;

  final int index;
  final Widget child;

  @override
  State<AppEntrance> createState() => _AppEntranceState();
}

class _AppEntranceState extends State<AppEntrance>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  late final AnimationController _controller;
  late final Animation<double> _progress;

  /// Kept alive, so that scrolling back does not play the entrance again.
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    final delay =
        AppEntrance.stagger * widget.index.clamp(0, AppEntrance.maxItems - 1);
    final total = AppMotion.slow + delay;
    _controller = AnimationController(vsync: this, duration: total);
    _progress = CurvedAnimation(
      parent: _controller,
      curve: Interval(
        delay.inMicroseconds / total.inMicroseconds,
        1,
        curve: AppMotion.curve,
      ),
    );
    if (widget.index >= AppEntrance.maxItems) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) _controller.value = 1;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return FadeTransition(
      opacity: _progress,
      alwaysIncludeSemantics: true,
      child: AnimatedBuilder(
        animation: _progress,
        builder: (context, child) => Transform.translate(
          offset: Offset(0, AppEntrance.rise * (1 - _progress.value)),
          child: child,
        ),
        child: widget.child,
      ),
    );
  }
}
