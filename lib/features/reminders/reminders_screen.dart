import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/host.dart';
import 'package:adhkari/features/push/push_providers.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/extra_editor.dart';
import 'package:adhkari/features/reminders/message_editor.dart';
import 'package:adhkari/features/reminders/nudge_editor.dart';
import 'package:adhkari/features/reminders/preset_chooser.dart';
import 'package:adhkari/features/reminders/status_card.dart';
import 'package:adhkari/features/reminders/prayer_editor.dart';
import 'package:adhkari/features/reminders/reminder_editor.dart';
import 'package:adhkari/features/reminders/share_pictures_editor.dart';
import 'package:adhkari/features/reminders/shown_editor.dart';
import 'package:adhkari/features/reminders/voice/voice_screen.dart';
import 'package:adhkari/features/season/season_settings.dart';
import 'package:adhkari/features/share_today/share_pick.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Everything about notifications: what the phone allows and what comes next,
/// how many, then each kind, and the switch that stops them all.
class RemindersScreen extends ConsumerStatefulWidget {
  const RemindersScreen({super.key});

  @override
  ConsumerState<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends ConsumerState<RemindersScreen> {
  late final AppLifecycleListener _lifecycle;

  /// The sections whose details are shown.
  final _open = <String>{};

  @override
  void initState() {
    super.initState();
    // The user may come back from the system settings.
    _lifecycle = AppLifecycleListener(
      onResume: () => ref
        ..invalidate(notificationsAllowedProvider)
        ..invalidate(batteryUnrestrictedProvider),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _setOpen(String section, bool open) =>
      setState(() => open ? _open.add(section) : _open.remove(section));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final noCity = ref.watch(settingsProvider.select((s) => s.prayer == null));
    final muted = ref.watch(settingsProvider.select((s) => s.muted));
    final content = ref.watch(contentProvider);
    final hasPictures = dailySharePool(content).isNotEmpty;
    final note = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(color: context.colors.textSecondary);
    const gap = SizedBox(height: AppSpacing.unit * 2);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.notifications)),
      body: ListView(
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpacing.screenMargin,
          AppSpacing.unit,
          AppSpacing.screenMargin,
          AppSpacing.unit * 4,
        ),
        children: [
          const NotificationStatusCard(),
          // The switch is at the end; what it does is said at the top.
          if (muted)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: AppSpacing.unit),
              child: Semantics(
                liveRegion: true,
                child: Text(l10n.allMuted, style: note),
              ),
            ),
          gap,
          const PresetChooser(),
          gap,
          SectionHeader(l10n.notifGroupPrayer),
          AppEntrance(
            child: PrayerEditor(
              open: _open.contains('prayer'),
              onOpen: (open) => _setOpen('prayer', open),
            ),
          ),
          gap,
          ListGroup(
            children: [
              NavRow(
                icon: AppIcons.adhan,
                title: l10n.adhanTitle,
                subtitle: l10n.adhanEntry,
                onTap: () => context.push(AppRoutes.adhan),
              ),
            ],
          ),
          gap,
          const AfterPrayerEditor(),
          gap,
          SectionHeader(l10n.notifGroupMine),
          const AppEntrance(index: 1, child: ReminderEditor()),
          gap,
          const PersonalEditor(),
          gap,
          if (!isIOS || ref.watch(pushGatewayProvider) != null) ...[
            const ShownEditor(),
            gap,
          ],
          SectionHeader(l10n.remGroup),
          AppEntrance(
            index: 2,
            child: FridayEditor(
              open: _open.contains('friday'),
              onOpen: (open) => _setOpen('friday', open),
            ),
          ),
          gap,
          // Beside the other Friday one, so that the two are told apart.
          const OccasionReminders(),
          gap,
          // The three dhikr that come through the day, told apart in one place.
          SectionHeader(l10n.voiceGroup),
          const AppEntrance(index: 2, child: VoiceEntry()),
          gap,
          AppEntrance(
            index: 3,
            child: NudgeEditor(
              open: _open.contains('nudges'),
              onOpen: (open) => _setOpen('nudges', open),
            ),
          ),
          gap,
          if (!isIOS) ...[const ShownEditor(popupOnly: true), gap],
          SectionHeader(l10n.notifGroupShare),
          const AppEntrance(index: 2, child: MessageEditor()),
          gap,
          if (hasPictures) ...[
            const AppEntrance(index: 2, child: SharePicturesEditor()),
            gap,
          ],
          ListGroup(
            children: [
              SwitchListTile(
                contentPadding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                title: Text(l10n.muteAll),
                subtitle: Text(l10n.muteAllNote),
                value: muted,
                onChanged: (on) => ref
                    .read(settingsProvider.notifier)
                    .change((s) => s.copyWith(muted: on)),
              ),
            ],
          ),
          gap,
          ListGroup(
            children: [
              if (noCity)
                NavRow(
                  icon: AppIcons.city,
                  title: l10n.chooseCity,
                  subtitle: l10n.linkReminders,
                  onTap: () => context.push(AppRoutes.cities),
                ),
              NavRow(
                icon: AppIcons.help,
                title: l10n.remindersTrouble,
                onTap: () => context.push(AppRoutes.reminderHelp),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
