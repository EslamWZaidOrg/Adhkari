import 'package:adhkari/app/placeholder_body.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class MemorizeScreen extends StatelessWidget {
  const MemorizeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(AppLocalizations.of(context).tabMemorize)),
      body: const PlaceholderBody(),
    );
  }
}
