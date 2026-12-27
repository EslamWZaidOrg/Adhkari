import 'package:adhkari/app/placeholder_body.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.appTitle),
        actionsPadding: const EdgeInsetsDirectional.only(end: 8),
        actions: [
          IconButton(
            onPressed: () => context.push(AppRoutes.settings),
            tooltip: l10n.settings,
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: const PlaceholderBody(),
    );
  }
}
