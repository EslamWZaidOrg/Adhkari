import 'package:adhkari/app/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Pages of adhkar that turn like an Arabic book, in both languages of the app:
/// the next one lies to the left.
///
/// [index] is the truth. [onSwiped] reports only pages that the reader turned
/// to, never those passed while the pager follows [index].
class DhikrPager extends StatefulWidget {
  const DhikrPager({
    required this.count,
    required this.index,
    required this.onSwiped,
    required this.page,
    this.onDrag,
    super.key,
  });

  final int count;
  final int index;
  final ValueChanged<int> onSwiped;

  /// The reader took hold of the page.
  final VoidCallback? onDrag;
  final IndexedWidgetBuilder page;

  @override
  State<DhikrPager> createState() => _DhikrPagerState();
}

class _DhikrPagerState extends State<DhikrPager> {
  late final _controller = PageController(initialPage: widget.index);

  /// The page that is shown, or being moved to.
  late int _target;

  /// Set while the pager follows [DhikrPager.index] by itself.
  bool _moving = false;
  int _moves = 0;

  @override
  void initState() {
    super.initState();
    _target = widget.index;
  }

  @override
  void didUpdateWidget(DhikrPager old) {
    super.didUpdateWidget(old);
    if (widget.index != _target) {
      _target = widget.index;
      _follow();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _follow() {
    _moving = true;
    final move = ++_moves;
    // The pager must not move while the tree is being built.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || move != _moves || !_controller.hasClients) return;
      // Only a neighbour is worth watching go by.
      if (MediaQuery.disableAnimationsOf(context) ||
          (_target - _controller.page!).abs() > 1.01) {
        _controller.jumpToPage(_target);
      } else {
        await _controller.animateToPage(
          _target,
          duration: AppMotion.slow,
          curve: AppMotion.curve,
        );
      }
      if (move == _moves) _moving = false;
    });
  }

  bool _onScroll(ScrollNotification notification) {
    // The pages scroll too.
    if (notification.depth != 0) return false;
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      _moving = false;
      _moves++;
      widget.onDrag?.call();
    } else if (notification is ScrollEndNotification && !_moving) {
      // A touch that stopped a move half way can leave another page in view.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _moving || !_controller.hasClients) return;
        if (_controller.position.isScrollingNotifier.value) return;
        if ((_controller.page! - _target).abs() > 0.01) _follow();
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.count == 1) return widget.page(context, 0);
    final direction = Directionality.of(context);
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: PageView.builder(
          controller: _controller,
          itemCount: widget.count,
          onPageChanged: (page) {
            if (_moving || page == _target) return;
            _target = page;
            widget.onSwiped(page);
          },
          itemBuilder: (context, i) => Directionality(
            textDirection: direction,
            child: widget.page(context, i),
          ),
        ),
      ),
    );
  }
}
