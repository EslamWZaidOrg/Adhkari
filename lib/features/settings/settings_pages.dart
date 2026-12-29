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
import 'package:adhkari/features/reminders/reminder_editor.dart';
import 'package:adhkari/features/settings/backup.dart';
import 'package:adhkari/features/settings/choice_bar.dart';
import 'package:adhkari/features/settings/settings_screen.dart';
import 'package:adhkari/features/share/app_share_sheet.dart';
import 'package:adhkari/features/suggestions/suggestion_controller.dart';
import 'package:adhkari/features/suggestions/suggestion_labels.dart';
import 'package:adhkari/features/suggestions/welcome_mode_dialog.dart';
import 'package:adhkari/features/tasbih/tasbih_controller.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// A switch row of a settings page.
class _Toggle extends ConsumerWidget {
  const _Toggle(this.title, this.value, this.edit, {this.note});

  final String title;
  final bool value;
  final AppSettings Function(AppSettings, bool) edit;
  final String? note;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final note = this.note;
    return SwitchListTile(
      contentPadding: const EdgeInsetsDirectional.symmetric(horizontal: 16),
      title: Text(title),
      subtitle: note == null ? null : Text(note),
      value: value,
      onChanged: (on) =>
          ref.read(settingsProvider.notifier).change((s) => edit(s, on)),
    );
  }
}

class ReadingSettingsScreen extends ConsumerWidget {
  const ReadingSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final content = ref.watch(contentProvider);
    final switches = [
      if (settings.language == AppLanguage.arabic)
        _Toggle(
          l10n.easternDigits,
          settings.easternDigits,
          (s, on) => s.copyWith(easternDigits: on),
        ),
      if (content.hasEnglish && !settings.seniorMode) ...[
        _Toggle(
          l10n.showTranslation,
          settings.showTranslation,
          (s, on) => s.copyWith(showTranslation: on),
        ),
        _Toggle(
          l10n.showTransliteration,
          settings.showTransliteration,
          (s, on) => s.copyWith(showTransliteration: on),
        ),
      ],
    ];
    return SettingsPage(
      title: l10n.readingAndFont,
      children: [
        const FontSizeEditor(),
        if (switches.isNotEmpty) ListGroup(children: switches),
      ],
    );
  }
}

class AppearanceSettingsScreen extends ConsumerWidget {
  const AppearanceSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    void change(AppSettings Function(AppSettings) edit) =>
        ref.read(settingsProvider.notifier).change(edit);
    return SettingsPage(
      title: l10n.appearanceAndLanguage,
      children: [
        _Titled(
          l10n.language,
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
        ),
        _Titled(
          l10n.appearance,
          ChoiceBar<ThemeMode>(
            choices: [
              (
                value: ThemeMode.system,
                label: l10n.themeSystem,
                icon: AppIcons.themeAuto,
              ),
              (
                value: ThemeMode.light,
                label: l10n.themeLight,
                icon: AppIcons.sun,
              ),
              (
                value: ThemeMode.dark,
                label: l10n.themeDark,
                icon: AppIcons.moon,
              ),
            ],
            selected: settings.themeMode,
            onSelected: (mode) => change((s) => s.copyWith(themeMode: mode)),
          ),
        ),
      ],
    );
  }
}

class _Titled extends StatelessWidget {
  const _Titled(this.title, this.child);

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionHeader(title),
      const SizedBox(height: AppSpacing.unit / 2),
      child,
    ],
  );
}

class CountingSettingsScreen extends ConsumerWidget {
  const CountingSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    return SettingsPage(
      title: l10n.counting,
      children: [
        ListGroup(
          children: [
            _Toggle(
              l10n.haptics,
              settings.haptics,
              (s, on) => s.copyWith(haptics: on),
            ),
            _Toggle(
              l10n.autoAdvance,
              settings.autoAdvance,
              (s, on) => s.copyWith(autoAdvance: on),
            ),
            if (!settings.seniorMode)
              _Toggle(
                l10n.volumeCount,
                settings.volumeCount,
                (s, on) => s.copyWith(volumeCount: on),
                note: l10n.volumeCountNote,
              ),
            if (!settings.seniorMode)
              _Toggle(
                l10n.inviteDailySetting,
                settings.appOffer.enabled,
                (s, on) => s.copyWith(
                  appOffer: AppOffer(enabled: on, doneDay: s.appOffer.doneDay),
                ),
              ),
            if (!settings.seniorMode)
              _Toggle(
                l10n.inviteOfferSetting,
                settings.sendOffer.enabled,
                // Turned on again, it starts afresh.
                (s, on) => s.copyWith(
                  sendOffer: s.sendOffer.copyWith(
                    enabled: on,
                    dismissals: on ? 0 : null,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class ReminderSettingsScreen extends ConsumerWidget {
  const ReminderSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final city = settings.prayer?.city;
    return SettingsPage(
      title: l10n.remindersAndPrayer,
      children: [
        ListGroup(
          children: [
            NavRow(
              icon: AppIcons.bell,
              title: l10n.notifications,
              onTap: () => context.push(AppRoutes.reminders),
            ),
            NavRow(
              icon: AppIcons.sparkle,
              title: l10n.welcomeSetting,
              subtitle: l10n.welcomeModeName(settings.welcome),
              onTap: () => showWelcomeModeDialog(context),
            ),
            NavRow(
              icon: AppIcons.clock,
              title: l10n.prayerTimes,
              subtitle: city == null ? l10n.chooseCity : l10n.cityName(city),
              onTap: () => context.push(AppRoutes.prayerTimes),
            ),
          ],
        ),
      ],
    );
  }
}

class DaySettingsScreen extends ConsumerWidget {
  const DaySettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final senior = ref.watch(settingsProvider.select((s) => s.seniorMode));
    return SettingsPage(
      title: l10n.dayAndDate,
      children: [
        ListGroup(
          children: [
            if (!senior) ..._dayTimes(context, ref),
            const _HijriAdjuster(),
          ],
        ),
      ],
    );
  }
}

class BackupSettingsScreen extends StatelessWidget {
  const BackupSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SettingsPage(
      title: l10n.backup,
      children: [
        Text(l10n.backupNote, style: Theme.of(context).textTheme.bodyMedium),
        const _Backup(),
      ],
    );
  }
}

class AboutSettingsScreen extends ConsumerWidget {
  const AboutSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final version = ref.watch(contentProvider).version;
    return SettingsPage(
      title: l10n.aboutAndSources,
      children: [
        const ShareAppRow(),
        ListGroup(
          children: [
            NavRow(
              icon: AppIcons.sources,
              title: l10n.sources,
              onTap: () => context.push(AppRoutes.sources),
            ),
            NavRow(
              icon: AppIcons.privacy,
              title: l10n.privacy,
              onTap: () => context.push(AppRoutes.privacy),
            ),
            NavRow(
              icon: AppIcons.info,
              title: l10n.versionInfo(appVersion, version),
            ),
          ],
        ),
      ],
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
              step(AppIcons.remove, l10n.hijriEarlier, -1),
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
              step(AppIcons.add, l10n.hijriLater, 1),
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
          icon: AppIcons.exportFile,
          title: l10n.exportBackup,
          onTap: () => _export(context, ref),
        ),
        NavRow(
          icon: AppIcons.importFile,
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
