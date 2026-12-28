import 'package:adhkari/app/placeholder_body.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(AppLocalizations.of(context).tabLibrary)),
      body: const PlaceholderBody(),
    );
  }
}
