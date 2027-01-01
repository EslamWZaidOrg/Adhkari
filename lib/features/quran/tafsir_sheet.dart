import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/app_link.dart';
import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/core/tafsir.dart';
import 'package:adhkari/features/dhikr/dhikr_text.dart';
import 'package:adhkari/features/dhikr/share_text.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A verse as the sheet needs it. [verseText] is Tanzil's, unchanged and
/// without the number at its end.
typedef TafsirVerse = ({
  int surah,
  int ayah,
  String surahName,
  String verseText,
});

/// The verse [step] places away from the one given, -1 or 1, or null where
/// there is none. It only looks: it is also asked to know which buttons work.
typedef TafsirNeighbor = TafsirVerse? Function(int surah, int ayah, int step);

/// Shows the tafsir of one verse. With [neighbor] there are buttons for the
/// verse before and after, and [onVerse] hears where they led.
Future<void> showTafsir(
  BuildContext context, {
  required int surah,
  required int ayah,
  required String surahName,
  required String verseText,
  TafsirNeighbor? neighbor,
  void Function(int surah, int ayah)? onVerse,
}) => showModalBottomSheet<void>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (context) => _TafsirSheet(
    (surah: surah, ayah: ayah, surahName: surahName, verseText: verseText),
    neighbor: neighbor,
    onVerse: onVerse,
  ),
);

/// What is sent: the verse, its tafsir and where both come from.
String composeTafsirShare(
  AppLocalizations l10n,
  TafsirVerse verse,
  String tafsir, {
  String? link,
}) => [
  verse.verseText,
  '${verse.surahName}: ${formatNumber(verse.ayah, eastern: true)}',
  '',
  l10n.tafsirName,
  tafsir,
  '',
  l10n.tafsirSource(tafsirSite, tafsirVersion),
  tanzilCredit,
  l10n.shareAppName,
  ?link,
].join('\n');

class _TafsirSheet extends ConsumerStatefulWidget {
  const _TafsirSheet(this.first, {this.neighbor, this.onVerse});

  final TafsirVerse first;
  final TafsirNeighbor? neighbor;
  final void Function(int surah, int ayah)? onVerse;

  @override
  ConsumerState<_TafsirSheet> createState() => _TafsirSheetState();
}

class _TafsirSheetState extends ConsumerState<_TafsirSheet> {
  late TafsirVerse _verse;
  late Future<String> _text;
  bool _shareFailed = false;

  @override
  void initState() {
    super.initState();
    _open(widget.first);
  }

  void _open(TafsirVerse verse) {
    _verse = verse;
    _text = ref.read(tafsirProvider).of(verse.surah, verse.ayah);
    _shareFailed = false;
  }

  void _go(TafsirVerse verse) {
    setState(() => _open(verse));
    widget.onVerse?.call(verse.surah, verse.ayah);
  }

  Future<void> _share(String tafsir) async {
    final text = composeTafsirShare(
      AppLocalizations.of(context),
      _verse,
      tafsir,
      link: ref.read(appLinkProvider),
    );
    final sent = await ref.read(platformProvider).shareText(text);
    if (mounted) setState(() => _shareFailed = !sent);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    final settings = ref.watch(settingsProvider);
    final size = settings.readingFontSize;
    final neighbor = widget.neighbor;
    final previous = neighbor?.call(_verse.surah, _verse.ayah, -1);
    final next = neighbor?.call(_verse.surah, _verse.ayah, 1);

    Widget step(TafsirVerse? to, IconData icon, String tooltip) => IconButton(
      icon: Icon(icon),
      tooltip: tooltip,
      onPressed: to == null ? null : () => _go(to),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // The next verse lies to the left in both languages, as in the reading
        // of adhkar.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.unit),
          child: Row(
            textDirection: TextDirection.rtl,
            children: [
              if (neighbor != null)
                Directionality(
                  textDirection: TextDirection.rtl,
                  child: step(previous, AppIcons.previous, l10n.tafsirPrevious),
                ),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    l10n.tafsirTitle(
                      _verse.surahName,
                      settings.number(_verse.ayah),
                    ),
                    textAlign: TextAlign.center,
                    style: theme.titleMedium,
                  ),
                ),
              ),
              if (neighbor != null)
                Directionality(
                  textDirection: TextDirection.rtl,
                  child: step(next, AppIcons.next, l10n.tafsirNext),
                ),
            ],
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            // Another verse starts at its top.
            key: ValueKey((_verse.surah, _verse.ayah)),
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.screenMargin,
              AppSpacing.unit,
              AppSpacing.screenMargin,
              AppSpacing.screenMargin,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: _verse.verseText),
                      TextSpan(
                        text:
                            ' \u06DD'
                            '${formatNumber(_verse.ayah, eastern: true)}',
                        style: TextStyle(color: colors.gold),
                      ),
                    ],
                  ),
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.center,
                  textScaler: dhikrScaler(context, size),
                  style: TextStyle(
                    fontFamily: AppFonts.quran,
                    fontSize: size,
                    height: 2.2,
                    color: colors.text,
                  ),
                ),
                const SizedBox(height: AppSpacing.unit),
                const GoldDivider(),
                const SizedBox(height: AppSpacing.unit * 2),
                FutureBuilder(
                  future: _text,
                  builder: (context, snapshot) {
                    // The text of the verse before stays in the snapshot while
                    // this one is read.
                    final done =
                        snapshot.connectionState == ConnectionState.done;
                    final tafsir = done ? snapshot.data : null;
                    if (done && snapshot.hasError) {
                      return Text(
                        l10n.tafsirFailed,
                        textAlign: TextAlign.center,
                        style: theme.bodyLarge,
                      );
                    }
                    if (tafsir == null) return const SizedBox(height: 96);
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          tafsir,
                          textDirection: TextDirection.rtl,
                          textScaler: dhikrScaler(context, size * 0.8),
                          style: TextStyle(
                            fontFamily: AppFonts.dhikr,
                            fontSize: size * 0.8,
                            height: dhikrLineHeight,
                            color: colors.text,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.unit * 2),
                        Text(
                          l10n.tafsirSource(tafsirSite, tafsirVersion),
                          textAlign: TextAlign.center,
                          style: theme.bodySmall?.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.unit),
                        OutlinedButton.icon(
                          onPressed: () => _share(tafsir),
                          icon: const Icon(AppIcons.share),
                          label: Text(
                            l10n.tafsirShare,
                            textAlign: TextAlign.center,
                          ),
                        ),
                        if (_shareFailed)
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              l10n.shareFailed,
                              textAlign: TextAlign.center,
                              style: theme.bodySmall,
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
