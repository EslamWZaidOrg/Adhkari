import 'package:adhkari/core/host.dart';
import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/app_info.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

const _pagePadding = EdgeInsetsDirectional.fromSTEB(
  AppSpacing.screenMargin,
  AppSpacing.unit,
  AppSpacing.screenMargin,
  AppSpacing.unit * 4,
);

class SourcesScreen extends ConsumerWidget {
  const SourcesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.sources)),
      body: ListView(
        padding: _pagePadding,
        children: [
          ListGroup(
            children: [
              for (final (title, body, link) in [
                (l10n.sourceQuran, l10n.sourceQuranBody, 'tanzil.net'),
                (l10n.tafsirSourceTitle, l10n.tafsirSourceBody, 'quranenc.com'),
                (
                  l10n.sourceAdhkar,
                  l10n.sourceAdhkarBody,
                  'github.com/Seen-Arabic/Morning-And-Evening-Adhkar-DB',
                ),
                (l10n.sourceHadith, l10n.sourceHadithBody, 'hadeethenc.com'),
                (
                  l10n.sourceAdhan,
                  l10n.sourceAdhanBody,
                  'commons.wikimedia.org',
                ),
                (l10n.sourceFonts, l10n.sourceFontsBody, null),
                (
                  l10n.sourceCities,
                  l10n.sourceCitiesBody,
                  'naturalearthdata.com',
                ),
                (
                  l10n.sourcePrayer,
                  l10n.sourcePrayerBody,
                  'pub.dev/packages/adhan_dart',
                ),
              ])
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(title, style: theme.titleMedium),
                      ),
                      const SizedBox(height: AppSpacing.unit / 2),
                      Text(
                        body,
                        style: theme.bodyMedium?.copyWith(
                          color: context.colors.textSecondary,
                        ),
                      ),
                      if (link == null)
                        const SizedBox(height: AppSpacing.unit)
                      else
                        TextButton(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            alignment: AlignmentDirectional.centerStart,
                          ),
                          onPressed: () => ref
                              .read(platformProvider)
                              .openLink('https://$link')
                              .ignore(),
                          child: Text(link, textDirection: TextDirection.ltr),
                        ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.unit * 2),
          ListGroup(
            children: [
              NavRow(
                icon: AppIcons.image,
                title: l10n.reciterPictures,
                onTap: () => context.push(AppRoutes.reciterPictures),
              ),
              NavRow(
                icon: AppIcons.licences,
                title: l10n.openLicenses,
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: l10n.appTitle,
                  applicationVersion: appVersion,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.unit * 4),
          // Tanzil requires its notice to travel with the text.
          const AppCard(
            child: _AssetText('assets/legal/tanzil.txt', builder: _plain),
          ),
        ],
      ),
    );
  }
}

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.privacy)),
      body: ListView(
        padding: _pagePadding,
        children: [
          _AssetText(
            'assets/legal/privacy_${l10n.localeName}${isIOS ? '_ios' : ''}.txt',
            builder: _editorial,
          ),
        ],
      ),
    );
  }
}

Widget _plain(BuildContext context, String text) => Text(
  text.trim(),
  textDirection: TextDirection.ltr,
  style: Theme.of(context).textTheme.bodySmall,
);

/// Lays out a text of blank-line separated blocks: the title, the date, then
/// paragraphs and titled lists. Every word of the file is shown.
Widget _editorial(BuildContext context, String text) {
  final theme = Theme.of(context).textTheme;
  final blocks = [
    for (final block in text.split('\n\n'))
      if (block.trim().isNotEmpty) block.trim().split('\n'),
  ];
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, lines) in blocks.indexed)
        Padding(
          padding: const EdgeInsetsDirectional.only(
            bottom: AppSpacing.unit * 2,
          ),
          child: switch (i) {
            0 => Semantics(
              header: true,
              child: Text(lines.join('\n'), style: theme.headlineSmall),
            ),
            1 => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(lines.join('\n'), style: theme.bodySmall),
                const SizedBox(height: AppSpacing.unit),
                const GoldDivider(),
              ],
            ),
            _ when lines.skip(1).any((l) => l.startsWith('- ')) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionHeader(lines.first.replaceFirst(RegExp(r':$'), '')),
                const SizedBox(height: AppSpacing.unit / 2),
                ListGroup(
                  children: [
                    for (final line in lines.skip(1))
                      Padding(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        child: Text(
                          line.startsWith('- ') ? line.substring(2) : line,
                          style: theme.bodyMedium,
                        ),
                      ),
                  ],
                ),
              ],
            ),
            _ => Text(lines.join('\n'), style: theme.bodyLarge),
          },
        ),
    ],
  );
}

class _AssetText extends StatefulWidget {
  const _AssetText(this.path, {required this.builder});

  final String path;
  final Widget Function(BuildContext, String) builder;

  @override
  State<_AssetText> createState() => _AssetTextState();
}

class _AssetTextState extends State<_AssetText> {
  late final Future<String> _text = rootBundle.loadString(widget.path);

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _text,
    builder: (context, snapshot) {
      final text = snapshot.data;
      return text == null
          ? const SizedBox.shrink()
          : widget.builder(context, text);
    },
  );
}
