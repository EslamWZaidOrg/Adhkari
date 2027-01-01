import 'dart:async';

import 'package:adhkari/features/remote/remote_state.dart';
import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/khatma.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/quran_providers.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/khatma/khatma_providers.dart';
import 'package:adhkari/features/khatma/khatma_reminder.dart';
import 'package:adhkari/features/settings/choice_bar.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Every choice starts the plan at once. With an [editId] it changes how long
/// that plan takes.
class KhatmaStartScreen extends ConsumerStatefulWidget {
  const KhatmaStartScreen({this.editId, super.key});

  final int? editId;

  @override
  ConsumerState<KhatmaStartScreen> createState() => _KhatmaStartScreenState();
}

class _KhatmaStartScreenState extends ConsumerState<KhatmaStartScreen> {
  bool _fromPlace = false;
  bool _busy = false;

  Khatma? get _editing => ref
      .read(khatmasProvider)
      .value
      ?.where((k) => k.id == widget.editId)
      .firstOrNull;

  /// [start] is later than today for a Ramadan that has not begun.
  Future<void> _choose({String? end, int? minutes, String? start}) async {
    if (_busy) return;
    final quran = ref.read(quranProvider).value;
    if (quran == null) return;
    _busy = true;
    final db = ref.read(databaseProvider);
    final router = GoRouter.of(context);
    final today = ref.read(khatmaDayProvider);
    if (widget.editId != null) {
      final khatma = _editing;
      if (khatma != null) {
        await db.updateKhatma(
          resumedKhatma(khatma, today).copyWith(
            endDay: Value(end),
            minutesPerDay: Value(minutes),
            startDay: start ?? khatma.startDay,
          ),
        );
      }
    } else {
      final place = ref.read(quranPlaceProvider).value;
      await db.addKhatma(
        KhatmasCompanion.insert(
          name: '',
          startDay: start ?? today,
          endDay: Value(end),
          minutesPerDay: Value(minutes),
          fromIndex: _fromPlace && place != null ? quran.indexOf(place.ref) : 0,
          toIndex: quran.length - 1,
        ),
      );
      if (mounted) await offerKhatmaReminder(context, ref);
    }
    if (!mounted) return;
    router.canPop() ? router.pop() : router.go(AppRoutes.home);
  }

  Future<void> _custom(String today) async {
    final first = parseDayKey(today);
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(first.year, first.month, first.day + 29),
      firstDate: first,
      lastDate: DateTime(first.year + 3, first.month, first.day),
    );
    if (picked != null && mounted) await _choose(end: dayKey(picked));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);
    final number = settings.number;
    final today = ref.watch(khatmaDayProvider);
    final quran = ref.watch(quranProvider).value;
    final text = ref.watch(khatmaTextProvider);
    final place = ref.watch(quranPlaceProvider).value;
    ref.watch(khatmasProvider);
    final editing = widget.editId == null ? null : _editing;
    final ramadan = ramadanPlan(today, shift: ref.watch(hijriShiftProvider));
    const gap = SizedBox(height: 16);

    // What the minutes of a day would have to cover.
    final from = editing != null
        ? editing.next
        : _fromPlace && place != null && quran != null
        ? quran.indexOf(place.ref)
        : 0;
    final to = editing?.toIndex ?? (quran == null ? 0 : quran.length - 1);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.editId == null ? l10n.khatmaNewTitle : l10n.khatmaEdit,
        ),
      ),
      body: quran == null || text == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: EdgeInsetsDirectional.fromSTEB(
                AppSpacing.screenMargin,
                8,
                AppSpacing.screenMargin,
                16 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                if (widget.editId == null &&
                    place != null &&
                    place.ref > const VerseRef(1, 1)) ...[
                  ChoiceBar<bool>(
                    choices: [
                      (value: false, label: l10n.khatmaFromStart, icon: null),
                      (value: true, label: l10n.khatmaFromPlace, icon: null),
                    ],
                    selected: _fromPlace,
                    onSelected: (value) => setState(() => _fromPlace = value),
                  ),
                  gap,
                ],
                ListGroup(
                  children: [
                    NavRow(
                      icon: AppIcons.calendar,
                      title: l10n.khatmaInDays(number(30)),
                      onTap: () => _choose(end: addDays(today, 29)),
                    ),
                    if (ramadan != null)
                      NavRow(
                        icon: AppIcons.moon,
                        title: l10n.khatmaInRamadan,
                        subtitle: l10n.khatmaRamadanNote,
                        onTap: () =>
                            _choose(start: ramadan.start, end: ramadan.end),
                      ),
                    NavRow(
                      icon: AppIcons.edit,
                      title: l10n.khatmaCustom,
                      onTap: () => _custom(today),
                    ),
                  ],
                ),
                gap,
                Semantics(
                  header: true,
                  child: Text(l10n.khatmaMinutesTitle, style: theme.titleSmall),
                ),
                const SizedBox(height: 8),
                ListGroup(
                  children: [
                    for (final minutes in khatmaMinuteChoices)
                      NavRow(
                        title: l10n.minutesShort(number(minutes)),
                        subtitle: l10n.khatmaDaysAbout(
                          number(
                            daysForMinutes(
                              text,
                              from,
                              to,
                              minutes,
                              settings.secondsPerWord,
                            ),
                          ),
                        ),
                        onTap: () => _choose(minutes: minutes),
                      ),
                  ],
                ),
                if (widget.editId == null) ...[
                  gap,
                  ListGroup(
                    children: [
                      NavRow(
                        icon: AppIcons.send,
                        title: l10n.khatmaFamily,
                        subtitle: l10n.khatmaFamilyNote,
                        onTap: () => context.push(AppRoutes.khatmaFamily),
                      ),
                    ],
                  ),
                ],
              ],
            ),
    );
  }
}
