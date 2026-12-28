import 'package:adhkari/app/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Centers short texts and scrolls long ones, with a visible scrollbar. The
/// edges fade only where there is more to read beyond them.
class ReadingScroll extends StatefulWidget {
  const ReadingScroll({required this.child, super.key});

  static const fadeHeight = 24.0;

  final Widget child;

  @override
  State<ReadingScroll> createState() => _ReadingScrollState();
}

class _ReadingScrollState extends State<ReadingScroll> {
  final _scroll = ScrollController();
  bool _above = false;
  bool _below = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  bool _measure(ScrollMetrics metrics) {
    final above = metrics.extentBefore > 0.5;
    final below = metrics.extentAfter > 0.5;
    if (above != _above || below != _below) {
      setState(() {
        _above = above;
        _below = below;
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final background = Theme.of(context).scaffoldBackgroundColor;
    // Short screens keep more of their height for the text.
    final vertical = MediaQuery.sizeOf(context).height < 640
        ? AppSpacing.unit * 1.5
        : AppSpacing.unit * 3;
    Widget fade({required bool top}) => PositionedDirectional(
      start: 0,
      // Leaves the scrollbar clear.
      end: AppSpacing.unit * 1.5,
      top: top ? 0 : null,
      bottom: top ? null : 0,
      height: ReadingScroll.fadeHeight,
      child: IgnorePointer(
        child: DecoratedBox(
          key: ValueKey(top ? 'fade-top' : 'fade-bottom'),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: top ? Alignment.topCenter : Alignment.bottomCenter,
              end: top ? Alignment.bottomCenter : Alignment.topCenter,
              colors: [background, background.withValues(alpha: 0)],
            ),
          ),
        ),
      ),
    );
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) => _measure(n.metrics),
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (n) => _measure(n.metrics),
        child: Stack(
          fit: StackFit.expand,
          children: [
            LayoutBuilder(
              builder: (context, box) => Scrollbar(
                controller: _scroll,
                thumbVisibility: true,
                child: SingleChildScrollView(
                  controller: _scroll,
                  padding: EdgeInsetsDirectional.symmetric(
                    horizontal: AppSpacing.screenMargin + AppSpacing.unit / 2,
                    vertical: vertical,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (box.maxHeight - vertical * 2).clamp(
                        0,
                        double.infinity,
                      ),
                    ),
                    child: Center(child: widget.child),
                  ),
                ),
              ),
            ),
            if (_above) fade(top: true),
            if (_below) fade(top: false),
          ],
        ),
      ),
    );
  }
}
