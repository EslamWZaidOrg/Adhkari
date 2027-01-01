import 'package:adhkari/app/widgets/app_card.dart';
import 'package:material_ui/material_ui.dart';

/// One card holding rows, with inset dividers between them.
class ListGroup extends StatelessWidget {
  const ListGroup({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsetsDirectional.zero,
      // A material of its own, so that the ink of the rows is drawn above the
      // card.
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, child) in children.indexed) ...[
              if (i > 0) const Divider(height: 1, indent: 12, endIndent: 12),
              child,
            ],
          ],
        ),
      ),
    );
  }
}
