import 'dart:async';

import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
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
import 'package:adhkari/features/settings/backup.dart';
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
    void change(AppSettings Function(AppSettings) edit) =>
        ref.read(settingsProvider.notifier).change(edit);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: ListView(
        padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.unit * 4),
        children: [
          _Header(l10n.language),
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.screenMargin,
            ),
            child: Wrap(
              spacing: AppSpacing.unit,
              children: [
                for (final (language, label) in [
                  (AppLanguage.arabic, l10n.languageArabic),
                  (AppLanguage.english, l10n.languageEnglish),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: settings.language == language,
                    onSelected: (_) => change((s) => s.inLanguage(language)),
                  ),
              ],
            ),
          ),
          _Header(l10n.reading),
          const FontSizeEditor(),
          SwitchListTile(
            title: Text(l10n.seniorMode),
            subtitle: Text(l10n.seniorModeNote),
            value: settings.seniorMode,
            onChanged: (on) => change((s) => s.copyWith(seniorMode: on)),
          ),
          if (settings.language == AppLanguage.arabic)
            SwitchListTile(
              title: Text(l10n.easternDigits),
              value: settings.easternDigits,
              onChanged: (on) => change((s) => s.copyWith(easternDigits: on)),
            ),
          if (ref.watch(contentProvider).hasEnglish &&
              !settings.seniorMode) ...[
            SwitchListTile(
              title: Text(l10n.showTranslation),
              value: settings.showTranslation,
              onChanged: (on) => change((s) => s.copyWith(showTranslation: on)),
            ),
            SwitchListTile(
              title: Text(l10n.showTransliteration),
              value: settings.showTransliteration,
              onChanged: (on) =>
                  change((s) => s.copyWith(showTransliteration: on)),
            ),
          ],
          _Header(l10n.appearance),
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.screenMargin,
            ),
            child: Wrap(
              spacing: AppSpacing.unit,
              children: [
                for (final (mode, label) in [
                  (ThemeMode.system, l10n.themeSystem),
                  (ThemeMode.light, l10n.themeLight),
                  (ThemeMode.dark, l10n.themeDark),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: settings.themeMode == mode,
                    onSelected: (_) =>
                        change((s) => s.copyWith(themeMode: mode)),
                  ),
              ],
            ),
          ),
          _Header(l10n.counting),
          SwitchListTile(
            title: Text(l10n.haptics),
            value: settings.haptics,
            onChanged: (on) => change((s) => s.copyWith(haptics: on)),
          ),
          SwitchListTile(
            title: Text(l10n.autoAdvance),
            value: settings.autoAdvance,
            onChanged: (on) => change((s) => s.copyWith(autoAdvance: on)),
          ),
          if (!settings.seniorMode)
            SwitchListTile(
              title: Text(l10n.volumeCount),
              subtitle: Text(l10n.volumeCountNote),
              value: settings.volumeCount,
              onChanged: (on) => change((s) => s.copyWith(volumeCount: on)),
            ),
          ListTile(
            title: Text(l10n.reminders),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(AppRoutes.reminders),
          ),
          ListTile(
            title: Text(l10n.prayerTimes),
            subtitle: settings.prayer == null
                ? null
                : Text(l10n.cityName(settings.prayer!.city)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(AppRoutes.prayerTimes),
          ),
          if (!settings.seniorMode) ...[
            _Header(l10n.dayTimes),
            const _DayTimes(),
          ],
          _Header(l10n.backup),
          const _Backup(),
          _Header(l10n.about),
          ListTile(
            title: Text(l10n.sources),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(AppRoutes.sources),
          ),
          ListTile(
            title: Text(l10n.privacy),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(AppRoutes.privacy),
          ),
          ListTile(
            title: Text(
              l10n.versionInfo(appVersion, ref.watch(contentProvider).version),
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.screenMargin,
        AppSpacing.unit * 3,
        AppSpacing.screenMargin,
        AppSpacing.unit,
      ),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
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
    final sample = ref
        .watch(contentProvider)
        .adhkar
        .where((d) => !d.isQuran)
        .firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (sample != null)
          Container(
            height: 160,
            margin: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.screenMargin,
            ),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(AppSpacing.unit * 2),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsetsDirectional.all(AppSpacing.unit * 2),
              child: DhikrText(sample, fontSize: size),
            ),
          ),
        ListTile(
          title: Text(l10n.fontSize),
          trailing: Text(
            settings.number(size.round()),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        Slider(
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
      ],
    );
  }
}

class _DayTimes extends ConsumerWidget {
  const _DayTimes();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final bounds = settings.bounds;

    Widget tile(String label, int minute, DayBounds Function(int) edit) =>
        ListTile(
          title: Text(label),
          trailing: Text(
            l10n.clockTime(minute, settings),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          onTap: () async {
            final messenger = ScaffoldMessenger.of(context);
            final picked = await pickMinute(context, minute);
            if (picked == null) return;
            final next = edit(picked);
            if (!next.isValid) {
              messenger.showSnackBar(
                SnackBar(content: Text(l10n.boundsInvalid)),
              );
              return;
            }
            await ref
                .read(settingsProvider.notifier)
                .change((s) => s.copyWith(bounds: next));
          },
        );

    return Column(
      children: [
        if (settings.prayer != null)
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.screenMargin,
            ),
            child: Text(l10n.boundsFollowPrayer),
          )
        else ...[
          tile(
            l10n.morningStart,
            bounds.morning,
            (m) => DayBounds(
              morning: m,
              evening: bounds.evening,
              sleep: bounds.sleep,
            ),
          ),
          tile(
            l10n.eveningStart,
            bounds.evening,
            (m) => DayBounds(
              morning: bounds.morning,
              evening: m,
              sleep: bounds.sleep,
            ),
          ),
        ],
        tile(
          l10n.sleepStart,
          bounds.sleep,
          (m) => DayBounds(
            morning: bounds.morning,
            evening: bounds.evening,
            sleep: m,
          ),
        ),
      ],
    );
  }
}

class _Backup extends ConsumerWidget {
  const _Backup();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpacing.screenMargin,
          ),
          child: Text(l10n.backupNote),
        ),
        ListTile(
          leading: const Icon(Icons.save_alt),
          title: Text(l10n.exportBackup),
          onTap: () => _export(context, ref),
        ),
        ListTile(
          leading: const Icon(Icons.settings_backup_restore),
          title: Text(l10n.importBackup),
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
      unawaited(sync());
      messenger.showSnackBar(SnackBar(content: Text(l10n.importDone)));
    } on InvalidBackup {
      messenger.showSnackBar(SnackBar(content: Text(l10n.importFailed)));
    } on Exception {
      messenger.showSnackBar(SnackBar(content: Text(l10n.backupError)));
    }
  }
}
