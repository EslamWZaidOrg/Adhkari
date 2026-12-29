import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/app_info.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/core/sync.dart';
import 'package:adhkari/features/dhikr/dhikr_text.dart';
import 'package:adhkari/features/reminders/reminder_editor.dart';
import 'package:adhkari/features/settings/choice_bar.dart';
import 'package:adhkari/features/settings/backup.dart';
import 'package:adhkari/features/suggestions/suggestion_controller.dart';
import 'package:adhkari/features/suggestions/suggestion_labels.dart';
import 'package:adhkari/features/suggestions/welcome_mode_dialog.dart';
import 'package:adhkari/features/tasbih/tasbih_controller.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final content = ref.watch(contentProvider);
    void change(AppSettings Function(AppSettings) edit) =>
        ref.read(settingsProvider.notifier).change(edit);
    Widget toggle(
      String title,
      bool value,
      AppSettings Function(AppSettings, bool) edit, {
      String? note,
    }) => SwitchListTile(
      contentPadding: const EdgeInsetsDirectional.symmetric(horizontal: 16),
      title: Text(title),
      subtitle: note == null ? null : Text(note),
      value: value,
      onChanged: (on) => change((s) => edit(s, on)),
    );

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
                settings.prayerAlerts.enabled,
              ].where((on) => on).length;
    final city = settings.prayer?.city;
    final readingSwitches = [
      if (settings.language == AppLanguage.arabic)
        toggle(
          l10n.easternDigits,
          settings.easternDigits,
          (s, on) => s.copyWith(easternDigits: on),
        ),
      if (content.hasEnglish && !settings.seniorMode) ...[
        toggle(
          l10n.showTranslation,
          settings.showTranslation,
          (s, on) => s.copyWith(showTranslation: on),
        ),
        toggle(
          l10n.showTransliteration,
          settings.showTransliteration,
          (s, on) => s.copyWith(showTransliteration: on),
        ),
      ],
    ];

    final sections = <(String, List<Widget>)>[
      (
        l10n.language,
        [
          ChoiceBar<AppLanguage>(
            choices: [
              (
                value: AppLanguage.arabic,
                label: l10n.languageArabic,
                icon: null,
              ),
              (
                value: AppLanguage.english,
                label: l10n.languageEnglish,
                icon: null,
              ),
            ],
            selected: settings.language,
            onSelected: (language) => change((s) => s.inLanguage(language)),
          ),
        ],
      ),
      (
        l10n.reading,
        [
          const FontSizeEditor(),
          if (readingSwitches.isNotEmpty) ListGroup(children: readingSwitches),
        ],
      ),
      (
        l10n.appearance,
        [
          ChoiceBar<ThemeMode>(
            choices: [
              (
                value: ThemeMode.system,
                label: l10n.themeSystem,
                icon: Icons.brightness_auto_outlined,
              ),
              (
                value: ThemeMode.light,
                label: l10n.themeLight,
                icon: Icons.light_mode_outlined,
              ),
              (
                value: ThemeMode.dark,
                label: l10n.themeDark,
                icon: Icons.dark_mode_outlined,
              ),
            ],
            selected: settings.themeMode,
            onSelected: (mode) => change((s) => s.copyWith(themeMode: mode)),
          ),
        ],
      ),
      (
        l10n.counting,
        [
          ListGroup(
            children: [
              toggle(
                l10n.haptics,
                settings.haptics,
                (s, on) => s.copyWith(haptics: on),
              ),
              toggle(
                l10n.autoAdvance,
                settings.autoAdvance,
                (s, on) => s.copyWith(autoAdvance: on),
              ),
              if (!settings.seniorMode)
                toggle(
                  l10n.volumeCount,
                  settings.volumeCount,
                  (s, on) => s.copyWith(volumeCount: on),
                  note: l10n.volumeCountNote,
                ),
            ],
          ),
        ],
      ),
      (
        l10n.accessibility,
        [
          ListGroup(
            children: [
              toggle(
                l10n.seniorMode,
                settings.seniorMode,
                (s, on) => s.copyWith(seniorMode: on),
                note: l10n.seniorModeNote,
              ),
            ],
          ),
        ],
      ),
      (
        l10n.remindersAndPrayer,
        [
          ListGroup(
            children: [
              NavRow(
                icon: Icons.notifications_none,
                title: l10n.notifications,
                subtitle: remindersOn == 0
                    ? l10n.remindersOff
                    : l10n.remindersOnCount(settings.number(remindersOn)),
                onTap: () => context.push(AppRoutes.reminders),
              ),
              NavRow(
                icon: Icons.auto_awesome_outlined,
                title: l10n.welcomeSetting,
                subtitle: l10n.welcomeModeName(settings.welcome),
                onTap: () => showWelcomeModeDialog(context),
              ),
              NavRow(
                icon: Icons.schedule_outlined,
                title: l10n.prayerTimes,
                subtitle: city == null ? l10n.chooseCity : l10n.cityName(city),
                onTap: () => context.push(AppRoutes.prayerTimes),
              ),
            ],
          ),
        ],
      ),
      (
        l10n.dayAndDate,
        [
          ListGroup(
            children: [
              if (!settings.seniorMode) ..._dayTimes(context, ref),
              const _HijriAdjuster(),
            ],
          ),
        ],
      ),
      (l10n.backup, [_Note(l10n.backupNote), const _Backup()]),
      (
        l10n.about,
        [
          ListGroup(
            children: [
              NavRow(
                icon: Icons.menu_book_outlined,
                title: l10n.sources,
                onTap: () => context.push(AppRoutes.sources),
              ),
              NavRow(
                icon: Icons.lock_outline,
                title: l10n.privacy,
                onTap: () => context.push(AppRoutes.privacy),
              ),
              NavRow(
                icon: Icons.info_outline,
                title: l10n.versionInfo(appVersion, content.version),
              ),
            ],
          ),
        ],
      ),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: ListView(
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpacing.screenMargin,
          AppSpacing.unit,
          AppSpacing.screenMargin,
          AppSpacing.unit * 4,
        ),
        children: [
          for (final (i, (title, children)) in sections.indexed)
            AppEntrance(
              index: i,
              child: Padding(
                padding: EdgeInsetsDirectional.only(
                  top: i == 0 ? 0 : AppSpacing.unit * 3,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SectionHeader(title),
                    const SizedBox(height: AppSpacing.unit / 2),
                    for (final (j, child) in children.indexed) ...[
                      if (j > 0) const SizedBox(height: AppSpacing.unit * 2),
                      child,
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A quiet line under a section title.
class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: Theme.of(context).textTheme.bodySmall);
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
      icon: const Icon(Icons.language),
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

/// The rows of the times that start the parts of the day.
List<Widget> _dayTimes(BuildContext context, WidgetRef ref) {
  final l10n = AppLocalizations.of(context);
  final settings = ref.watch(settingsProvider);
  final bounds = settings.bounds;

  Widget row(
    IconData icon,
    String label,
    int minute,
    DayBounds Function(int) edit,
  ) => NavRow(
    icon: icon,
    title: label,
    subtitle: l10n.clockTime(minute, settings),
    onTap: () async {
      final messenger = ScaffoldMessenger.of(context);
      final picked = await pickMinute(context, minute);
      if (picked == null) return;
      final next = edit(picked);
      if (!next.isValid) {
        messenger.showSnackBar(SnackBar(content: Text(l10n.boundsInvalid)));
        return;
      }
      await ref
          .read(settingsProvider.notifier)
          .change((s) => s.copyWith(bounds: next));
    },
  );

  return [
    if (settings.prayer != null)
      Padding(
        padding: const EdgeInsetsDirectional.all(16),
        child: Text(l10n.boundsFollowPrayer),
      )
    else ...[
      row(
        AppIcons.wird(WirdKind.morning),
        l10n.morningStart,
        bounds.morning,
        (m) =>
            DayBounds(morning: m, evening: bounds.evening, sleep: bounds.sleep),
      ),
      row(
        AppIcons.wird(WirdKind.evening),
        l10n.eveningStart,
        bounds.evening,
        (m) =>
            DayBounds(morning: bounds.morning, evening: m, sleep: bounds.sleep),
      ),
    ],
    row(
      AppIcons.wird(WirdKind.sleep),
      l10n.sleepStart,
      bounds.sleep,
      (m) =>
          DayBounds(morning: bounds.morning, evening: bounds.evening, sleep: m),
    ),
  ];
}

/// Moves the calculated Hijri date by a few days, showing the result.
class _HijriAdjuster extends ConsumerWidget {
  const _HijriAdjuster();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final theme = Theme.of(context).textTheme;
    final days = settings.hijriAdjustment;
    const max = AppSettings.maxHijriAdjustment;

    Widget step(IconData icon, String tooltip, int delta) =>
        IconButton.outlined(
          tooltip: tooltip,
          style: IconButton.styleFrom(
            side: BorderSide(color: context.colors.border),
          ),
          onPressed: (days + delta).abs() > max
              ? null
              : () => ref
                    .read(settingsProvider.notifier)
                    .change((s) => s.copyWith(hijriAdjustment: days + delta)),
          icon: Icon(icon, size: AppIconSize.inline),
        );

    return Padding(
      padding: const EdgeInsetsDirectional.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.hijriAdjust, style: theme.bodyLarge),
          const SizedBox(height: AppSpacing.unit / 2),
          Semantics(
            liveRegion: true,
            child: Text(
              l10n.hijriDate(ref.watch(nowProvider), settings),
              style: theme.titleMedium?.copyWith(color: context.colors.gold),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              step(Icons.remove, l10n.hijriEarlier, -1),
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 120),
                  child: Text(
                    days == 0
                        ? l10n.hijriNoShift
                        : '${days > 0 ? '+' : ''}${settings.number(days)}',
                    textAlign: TextAlign.center,
                    // The sign stays before the number in Arabic too.
                    textDirection: days == 0 ? null : TextDirection.ltr,
                    style: days == 0 ? theme.titleSmall : theme.titleLarge,
                  ),
                ),
              ),
              step(Icons.add, l10n.hijriLater, 1),
            ],
          ),
          const SizedBox(height: 12),
          Text(l10n.hijriNote, style: theme.bodySmall),
        ],
      ),
    );
  }
}

class _Backup extends ConsumerWidget {
  const _Backup();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return ListGroup(
      children: [
        NavRow(
          icon: Icons.save_alt,
          title: l10n.exportBackup,
          onTap: () => _export(context, ref),
        ),
        NavRow(
          icon: Icons.settings_backup_restore,
          title: l10n.importBackup,
          onTap: () => _import(context, ref),
        ),
      ],
    );
  }

  Future<void> _export(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final now = ref.read(clockProvider)();
    try {
      final saved = await ref
          .read(platformProvider)
          .saveFile(
            'adhkari-${dayKey(now)}.json',
            await exportBackup(ref.read(databaseProvider), now),
          );
      if (saved) {
        messenger.showSnackBar(SnackBar(content: Text(l10n.exportDone)));
      }
    } on Exception {
      messenger.showSnackBar(SnackBar(content: Text(l10n.backupError)));
    }
  }

  Future<void> _import(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    // Riverpod objects are read up front: the screen may close meanwhile.
    final db = ref.read(databaseProvider);
    final settings = ref.read(settingsProvider.notifier);
    final sync = ref.read(syncProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      final source = await ref.read(platformProvider).openFile();
      if (source == null || !context.mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(l10n.importConfirm),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l10n.replace),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      await importBackup(db, source);
      await settings.reload();
      container.invalidate(tasbihProvider);
      container.invalidate(suggestionProvider);
      unawaited(sync());
      messenger.showSnackBar(SnackBar(content: Text(l10n.importDone)));
    } on InvalidBackup {
      messenger.showSnackBar(SnackBar(content: Text(l10n.importFailed)));
    } on Exception {
      messenger.showSnackBar(SnackBar(content: Text(l10n.backupError)));
    }
  }
}
