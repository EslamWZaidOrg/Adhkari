import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// A screen that a link may open with nothing beneath it: back then goes to
/// [location] in place of leaving the app.
class BackFallback extends StatelessWidget {
  const BackFallback({
    required this.location,
    required this.title,
    required this.body,
    this.actions,
    super.key,
  });

  final String location;
  final String title;
  final Widget body;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    final canPop = GoRouter.of(context).canPop();
    return PopScope(
      canPop: canPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go(location);
      },
      child: Scaffold(
        appBar: AppBar(
          leading: canPop
              ? null
              : BackButton(onPressed: () => context.go(location)),
          title: Text(title),
          actions: actions,
        ),
        body: body,
      ),
    );
  }
}
