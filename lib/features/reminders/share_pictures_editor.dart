import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/reminder_editor.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The notifications that offer a picture to share, in one card.
class SharePicturesEditor extends ConsumerWidget {
  const SharePicturesEditor({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);
    final pictures = settings.pictures;

    Future<void> save(ShareSlot? slot, {bool? on, int? minute}) => ref
        .read(settingsProvider.notifier)
        .change(
          (s) => s.copyWith(
            pictures: s.pictures.withSlot(slot, on: on, minute: minute),
          ),
        );

    Widget row(ShareSlot? slot, String name) => ReminderRow(
      icon: AppIcons.share,
      name: name,
      time: l10n.clockTime(pictures.minuteOf(slot), settings),
      on: pictures.isOn(slot),
      onChanged: (on) async {
        final why = l10n.permissionWhyNudges;
        if (on && !await ensureNotificationsAllowed(context, ref, why: why)) {
          return;
        }
        await save(slot, on: on);
      },
      onEdit: () async {
        final minute = await pickMinute(context, pictures.minuteOf(slot));
        if (minute != null) await save(slot, minute: minute);
      },
    );

    return ListGroup(
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(l10n.dailyPictures, style: theme.titleMedium),
              ),
              const SizedBox(height: 4),
              Text(l10n.dailyPicturesNote, style: theme.bodySmall),
            ],
          ),
        ),
        row(null, l10n.dailyShareTitle),
        row(ShareSlot.thursday, l10n.dailyThursdayTitle),
        row(ShareSlot.friday, l10n.dailyFridayTitle),
      ],
    );
  }
}
