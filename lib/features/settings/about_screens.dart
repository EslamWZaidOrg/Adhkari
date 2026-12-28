import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/app_info.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class SourcesScreen extends ConsumerWidget {
  const SourcesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.sources)),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(AppSpacing.screenMargin),
        children: [
          for (final (title, body, link) in [
            (l10n.sourceQuran, l10n.sourceQuranBody, 'tanzil.net'),
            (
              l10n.sourceAdhkar,
              l10n.sourceAdhkarBody,
              'github.com/Seen-Arabic/Morning-And-Evening-Adhkar-DB',
            ),
            (l10n.sourceHadith, l10n.sourceHadithBody, 'hadeethenc.com'),
            (l10n.sourceFonts, l10n.sourceFontsBody, null),
            (l10n.sourceCities, l10n.sourceCitiesBody, 'naturalearthdata.com'),
            (
              l10n.sourcePrayer,
              l10n.sourcePrayerBody,
              'pub.dev/packages/adhan_dart',
            ),
          ]) ...[
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.unit / 2),
            Text(body, style: theme.textTheme.bodyLarge),
            if (link != null)
              TextButton(
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  alignment: AlignmentDirectional.centerStart,
                ),
                onPressed: () => ref
                    .read(platformProvider)
                    .openLink('https://$link')
                    .ignore(),
                child: Text(link, textDirection: TextDirection.ltr),
              ),
            const SizedBox(height: AppSpacing.unit * 3),
          ],
          OutlinedButton(
            onPressed: () => showLicensePage(
              context: context,
              applicationName: l10n.appTitle,
              applicationVersion: appVersion,
            ),
            child: Text(l10n.openLicenses),
          ),
          const SizedBox(height: AppSpacing.unit * 3),
          // Tanzil requires its notice to travel with the text.
          const _AssetText('assets/legal/tanzil.txt', ltr: true),
        ],
      ),
    );
  }
}

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(AppLocalizations.of(context).privacy)),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(AppSpacing.screenMargin),
        children: [
          _AssetText(
            'assets/legal/privacy_${AppLocalizations.of(context).localeName}.txt',
          ),
        ],
      ),
    );
  }
}

class _AssetText extends StatefulWidget {
  const _AssetText(this.path, {this.ltr = false});

  final String path;
  final bool ltr;

  @override
  State<_AssetText> createState() => _AssetTextState();
}

class _AssetTextState extends State<_AssetText> {
  late final Future<String> _text = rootBundle.loadString(widget.path);

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _text,
    builder: (context, snapshot) => Text(
      snapshot.data ?? '',
      textDirection: widget.ltr ? TextDirection.ltr : null,
      style: Theme.of(context).textTheme.bodyLarge,
    ),
  );
}
