import 'package:adhkari/features/remote/remote_state.dart';
import 'package:adhkari/core/host.dart';
import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/app_info.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/reminder_editor.dart';
import 'package:adhkari/features/dhikr/dhikr_text.dart';
import 'package:adhkari/features/settings/tilawa_card.dart';
import 'package:adhkari/features/share/app_share_sheet.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// A short index: each row says what is chosen and opens its own page. Only
/// the senior mode is switched here.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final content = ref.watch(contentProvider);

    final theme = switch (settings.themeMode) {
      ThemeMode.system => l10n.themeSystem,
      ThemeMode.light => l10n.themeLight,
      ThemeMode.dark => l10n.themeDark,
    };
    final language = settings.language == AppLanguage.arabic
        ? l10n.languageArabic
        : l10n.languageEnglish;
    final counting = [
      if (settings.haptics) l10n.countingHaptics,
      if (settings.autoAdvance) l10n.countingAuto,
      if (settings.volumeCount && !settings.seniorMode && !isIOS)
        l10n.countingVolume,
    ];
    final remindersOn = settings.muted
        ? 0
        : WirdKind.timed
                  .where(
                    (k) => content.has(k) && settings.reminders[k]!.enabled,
                  )
                  .length +
              [
                settings.nudges.enabled,
                settings.nudges.friday,
                settings.pictures.any,
                settings.prayerAlerts.enabled,
                // On from the start, so counted only once it can arrive.
                settings.message.enabled &&
                    (ref.watch(notificationsAllowedProvider).value ?? false),
              ].where((on) => on).length;
    final city = settings.prayer?.city;

    final showIcon = _showsIcons(context);
    Widget page(IconData icon, String title, String subtitle, String route) =>
        NavRow(
          icon: showIcon ? icon : null,
          title: title,
          subtitle: subtitle,
          onTap: () => context.push(route),
        );

    final groups = <Widget>[
      const ShareAppRow(),
      ListGroup(
        children: [
          page(
            AppIcons.text,
            l10n.readingAndFont,
            l10n.fontSizeValue(
              settings.number(settings.readingFontSize.round()),
            ),
            AppRoutes.settingsReading,
          ),
          page(
            AppIcons.themeAuto,
            l10n.appearanceAndLanguage,
            '$language · $theme',
            AppRoutes.settingsAppearance,
          ),
          page(
            AppIcons.target,
            l10n.counting,
            counting.isEmpty
                ? l10n.countingPlain
                : counting.join(l10n.localeName == 'ar' ? '، ' : ', '),
            AppRoutes.settingsCounting,
          ),
        ],
      ),
      const _SeniorSwitch(),
      ListGroup(
        children: [
          page(
            AppIcons.bell,
            l10n.remindersAndPrayer,
            [
              remindersOn == 0
                  ? l10n.remindersOff
                  : l10n.remindersOnCount(settings.number(remindersOn)),
              if (city != null) l10n.cityName(city),
            ].join(' · '),
            AppRoutes.settingsReminders,
          ),
          page(
            AppIcons.calendar,
            l10n.dayAndDate,
            l10n.hijriDate(
              ref.watch(nowProvider),
              settings,
              ref.watch(hijriShiftProvider),
            ),
            AppRoutes.settingsDay,
          ),
        ],
      ),
      const TilawaCard(),
      ListGroup(
        children: [
          NavRow(
            icon: showIcon ? AppIcons.help : null,
            title: l10n.support,
            subtitle: l10n.supportNote,
            onTap: () => _support(context, ref),
          ),
          page(
            AppIcons.info,
            l10n.aboutAndSources,
            l10n.versionInfo(appVersion, content.version),
            AppRoutes.settingsAbout,
          ),
        ],
      ),
    ];

    return SettingsPage(title: l10n.settings, children: groups);
  }
}

/// The owner of the app, on WhatsApp.
const supportNumber = '201128968983';

/// Opens a chat that already says which version the words are about.
Future<void> _support(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final opened = await ref
      .read(platformProvider)
      .openLink(
        Uri.https('wa.me', '/$supportNumber', {
          'text': l10n.supportMessage(appVersion),
        }).toString(),
      );
  if (!opened) {
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.supportFailed('+$supportNumber'))),
    );
  }
}

class _SeniorSwitch extends ConsumerWidget {
  const _SeniorSwitch();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final senior = ref.watch(settingsProvider.select((s) => s.seniorMode));
    final theme = Theme.of(context).textTheme;
    final showIcon = _showsIcons(context);
    return ListGroup(
      children: [
        SwitchListTile(
          contentPadding: const EdgeInsetsDirectional.symmetric(
            horizontal: 16,
            vertical: 4,
          ),
          secondary: showIcon
              ? IconTile(AppIcons.largeText, selected: senior, size: 40)
              : null,
          title: Text(l10n.seniorMode, style: theme.bodyLarge),
          subtitle: Text(l10n.seniorModeNote, style: theme.bodySmall),
          value: senior,
          onChanged: (on) => ref
              .read(settingsProvider.notifier)
              .change((s) => s.copyWith(seniorMode: on)),
        ),
      ],
    );
  }
}

/// The icons give their room to the text on a narrow phone with large text.
bool _showsIcons(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= 360 ||
    MediaQuery.textScalerOf(context).scale(14) / 14 <= 1.3;

/// The frame of the settings and of each of its pages: the title and a list of
/// cards with room between them.
class SettingsPage extends StatelessWidget {
  const SettingsPage({required this.title, required this.children, super.key});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpacing.screenMargin,
          AppSpacing.unit,
          AppSpacing.screenMargin,
          AppSpacing.unit * 4,
        ),
        children: [
          for (final (i, child) in children.indexed)
            AppEntrance(
              index: i,
              child: Padding(
                padding: EdgeInsetsDirectional.only(
                  top: i == 0 ? 0 : AppSpacing.unit * 2,
                ),
                child: child,
              ),
            ),
        ],
      ),
    );
  }
}

/// Switches to the language that is not in use, named in that language.
class OtherLanguageButton extends ConsumerWidget {
  const OtherLanguageButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final english =
        ref.watch(settingsProvider.select((s) => s.language)) ==
        AppLanguage.english;
    return TextButton.icon(
      onPressed: () => ref
          .read(settingsProvider.notifier)
          .change(
            (s) => s.inLanguage(
              english ? AppLanguage.arabic : AppLanguage.english,
            ),
          ),
      icon: const Icon(AppIcons.language),
      label: Text(english ? l10n.languageArabic : l10n.languageEnglish),
    );
  }
}

/// A slider with a live preview of a real dhikr.
class FontSizeEditor extends ConsumerStatefulWidget {
  const FontSizeEditor({super.key});

  @override
  ConsumerState<FontSizeEditor> createState() => _FontSizeEditorState();
}

class _FontSizeEditorState extends ConsumerState<FontSizeEditor> {
  /// The value while dragging. It is stored when the finger is lifted.
  double? _dragging;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final min = settings.seniorMode
        ? AppSettings.seniorFontSize
        : AppSettings.minFontSize;
    final size = _dragging ?? settings.readingFontSize;
    // The shortest text of a few words, so that the preview shows lines of
    // real length and rarely needs to scroll.
    final samples =
        ref
            .watch(contentProvider)
            .adhkar
            .where((d) => d.isCounted && !d.isQuran && d.words.length >= 6)
            .toList()
          ..sort((a, b) => a.text.length.compareTo(b.text.length));
    final sample = samples.firstOrNull;
    final theme = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsetsDirectional.only(bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (sample != null) ...[
            // A fixed height, so that the slider does not move under the
            // finger while the text grows.
            SizedBox(
              height:
                  168 *
                  (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(
                    1,
                    1.8,
                  ),
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsetsDirectional.all(16),
                  child: DhikrText(sample, fontSize: size),
                ),
              ),
            ),
            const Divider(height: 1, indent: 16, endIndent: 16),
          ],
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 0),
            child: Row(
              children: [
                Expanded(child: Text(l10n.fontSize, style: theme.bodyLarge)),
                const SizedBox(width: AppSpacing.unit),
                Text(
                  settings.number(size.round()),
                  style: theme.titleLarge?.copyWith(color: context.colors.gold),
                ),
              ],
            ),
          ),
          SliderTheme(
            // A clean track: a dot for every size is noise.
            data: SliderTheme.of(context)
                .copyWith(tickMarkShape: SliderTickMarkShape.noTickMark),
            child: Slider(
              value: size,
              min: min,
              max: AppSettings.maxFontSize,
              divisions: (AppSettings.maxFontSize - min).round(),
              semanticFormatterCallback: (v) => settings.number(v.round()),
              onChanged: (v) => setState(() => _dragging = v),
              onChangeEnd: (v) async {
                await ref
                    .read(settingsProvider.notifier)
                    .change((s) => s.copyWith(fontSize: v));
                if (mounted) setState(() => _dragging = null);
              },
            ),
          ),
        ],
      ),
    );
  }
}
