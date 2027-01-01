/// Who made each picture of a reciter that the app carries, under what licence,
/// and where it is from. The licences ask for this.
library;

import 'dart:convert';

import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/listen/listen_data.dart';
import 'package:adhkari/features/listen/reciter_avatar.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const reciterSourcesAsset = 'assets/reciters/sources.json';

typedef PictureCredit = ({
  int reciter,
  String author,
  String license,
  String licenseUrl,
  String page,
});

List<PictureCredit> parsePictureCredits(String json) => [
  for (final row in (jsonDecode(json) as List).cast<Map<String, dynamic>>())
    (
      reciter: row['reciter'] as int,
      author: row['author'] as String,
      license: row['license'] as String,
      licenseUrl: row['licenseUrl'] as String,
      page: row['page'] as String,
    ),
];

final _creditsProvider = FutureProvider.autoDispose<List<PictureCredit>>((
  ref,
) async {
  // Read without `loadString`, which may wait for another isolate.
  final data = await rootBundle.load(reciterSourcesAsset);
  return parsePictureCredits(utf8.decode(Uint8List.sublistView(data)));
});

class ReciterCreditsScreen extends ConsumerWidget {
  const ReciterCreditsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final language = ref.watch(settingsProvider).language.code;
    final credits = ref.watch(_creditsProvider).value ?? const [];
    final catalog = ref.watch(recitationCatalogProvider).value;

    String nameOf(int reciter) =>
        catalog?.readings
            .where((r) => r.reciter == reciter)
            .firstOrNull
            ?.name(language) ??
        '$reciter';

    Widget link(String label, String address) => TextButton(
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 8),
        alignment: AlignmentDirectional.centerStart,
      ),
      onPressed: () => ref.read(platformProvider).openLink(address).ignore(),
      child: Text(label),
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.reciterPictures)),
      body: ListView(
        padding: EdgeInsetsDirectional.fromSTEB(
          AppSpacing.screenMargin,
          AppSpacing.unit,
          AppSpacing.screenMargin,
          AppSpacing.unit * 4 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Text(l10n.reciterPicturesNote, style: theme.bodyMedium),
          for (final credit in credits) ...[
            const SizedBox(height: 12),
            AppCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ReciterAvatar(
                    reciter: credit.reciter,
                    name: nameOf(credit.reciter),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(nameOf(credit.reciter), style: theme.titleSmall),
                        Text(
                          l10n.reciterPictureAuthor(credit.author),
                          style: theme.bodySmall,
                        ),
                        if (credit.licenseUrl.isEmpty)
                          Text(
                            l10n.reciterPictureLicence(credit.license),
                            style: theme.bodySmall,
                          )
                        else
                          link(
                            l10n.reciterPictureLicence(credit.license),
                            credit.licenseUrl,
                          ),
                        link(l10n.reciterPicturePage, credit.page),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
