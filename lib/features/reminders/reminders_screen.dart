import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/message_editor.dart';
import 'package:adhkari/features/reminders/nudge_editor.dart';
import 'package:adhkari/features/reminders/on_time.dart';
import 'package:adhkari/features/reminders/prayer_editor.dart';
import 'package:adhkari/features/reminders/reminder_editor.dart';
import 'package:adhkari/features/reminders/reminder_service.dart';
import 'package:adhkari/features/reminders/share_pictures_editor.dart';
import 'package:adhkari/features/share_today/share_pick.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Everything about notifications: the wird reminders, the dhikr of the day,
/// Friday, the switch that stops them all and the state of the permission.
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
      onResume: () => ref.invalidate(notificationsAllowedProvider),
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
    final allowed = ref.watch(notificationsAllowedProvider).value;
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
          if (allowed != null) _Permission(allowed: allowed),
          // The switch is at the end; what it does is said at the top.
          if (muted)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: AppSpacing.unit),
              child: Semantics(
                liveRegion: true,
                child: Text(l10n.allMuted, style: note),
              ),
            ),
          const OnTimeCard(),
          gap,
          AppEntrance(
            child: PrayerEditor(
              open: _open.contains('prayer'),
              onOpen: (open) => _setOpen('prayer', open),
            ),
          ),
          gap,
          const AppEntrance(index: 1, child: ReminderEditor()),
          gap,
          const AppEntrance(index: 2, child: MessageEditor()),
          gap,
          if (hasPictures) ...[
            const AppEntrance(index: 2, child: SharePicturesEditor()),
            gap,
          ],
          AppEntrance(
            index: 3,
            child: NudgeEditor(
              open: _open.contains('nudges'),
              onOpen: (open) => _setOpen('nudges', open),
            ),
          ),
          gap,
          AppEntrance(
            index: 4,
            child: FridayEditor(
              open: _open.contains('friday'),
              onOpen: (open) => _setOpen('friday', open),
            ),
          ),
          gap,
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
              if (allowed ?? false)
                NavRow(
                  icon: AppIcons.bellActive,
                  title: l10n.sendTest,
                  onTap: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    await ref.read(reminderServiceProvider).sendTest(l10n);
                    messenger.showSnackBar(
                      SnackBar(content: Text(l10n.testSent)),
                    );
                  },
                ),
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

/// What the phone allows, and the way to fix it.
class _Permission extends ConsumerWidget {
  const _Permission({required this.allowed});

  final bool allowed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                allowed ? AppIcons.checkCircle : AppIcons.blocked,
                color: context.colors.gold,
                size: AppIconSize.inline,
              ),
              const SizedBox(width: AppSpacing.unit),
              Expanded(
                child: Text(
                  allowed ? l10n.troubleStatusOn : l10n.troubleStatusOff,
                ),
              ),
            ],
          ),
          if (!allowed) ...[
            const SizedBox(height: AppSpacing.unit),
            Text(l10n.nothingArrives),
            const SizedBox(height: AppSpacing.unit * 1.5),
            OutlinedButton(
              onPressed: () async {
                final service = ref.read(reminderServiceProvider);
                // Android stops asking after two refusals: then the settings.
                if (!await service.requestPermission()) {
                  await service.openSettings();
                }
                ref.invalidate(notificationsAllowedProvider);
              },
              child: Text(l10n.allow),
            ),
          ],
        ],
      ),
    );
  }
}
