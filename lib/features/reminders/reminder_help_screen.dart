import 'package:adhkari/core/host.dart';
import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/reminder_service.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Helps when reminders do not arrive: permission, test, battery.
class ReminderHelpScreen extends ConsumerStatefulWidget {
  const ReminderHelpScreen({super.key});

  @override
  ConsumerState<ReminderHelpScreen> createState() => _ReminderHelpScreenState();
}

class _ReminderHelpScreenState extends ConsumerState<ReminderHelpScreen> {
  late final AppLifecycleListener _lifecycle;
  bool? _allowed;

  ReminderService get _service => ref.read(reminderServiceProvider);

  @override
  void initState() {
    super.initState();
    // The user may come back from the system settings.
    _lifecycle = AppLifecycleListener(onResume: _check);
    _check();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    final allowed = await _service.isAllowed();
    if (mounted) setState(() => _allowed = allowed);
  }

  void _tell(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    final allowed = _allowed;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.remindersTrouble)),
      body: ListView(
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpacing.screenMargin,
          AppSpacing.unit,
          AppSpacing.screenMargin,
          AppSpacing.unit * 4,
        ),
        children: [
          _Step(
            number: 1,
            title: l10n.helpStepPermission,
            children: [
              if (allowed != null)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      allowed ? AppIcons.checkCircle : AppIcons.blocked,
                      color: colors.gold,
                      size: AppIconSize.inline,
                    ),
                    const SizedBox(width: AppSpacing.unit),
                    Expanded(
                      child: Text(
                        allowed ? l10n.troubleStatusOn : l10n.troubleStatusOff,
                        style: theme.titleMedium,
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: AppSpacing.unit * 2),
              if (allowed ?? false)
                FilledButton(
                  onPressed: () async {
                    await _service.sendTest(l10n);
                    _tell(l10n.testSent);
                  },
                  child: Text(l10n.sendTest, textAlign: TextAlign.center),
                )
              else
                FilledButton(
                  onPressed: () async {
                    if (!await _service.requestPermission()) {
                      await _service.openSettings();
                    }
                    await _check();
                  },
                  child: Text(l10n.allow),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.unit * 2),
          if (!isIOS) ...[
            _Step(
              number: 2,
              title: l10n.batteryTitle,
              children: [
                Text(l10n.batteryNote),
                const SizedBox(height: AppSpacing.unit * 2),
                OutlinedButton(
                  onPressed: () async {
                    if (!await ref
                        .read(platformProvider)
                        .openBatterySettings()) {
                      _tell(l10n.batteryUnavailable);
                    }
                  },
                  child: Text(l10n.batteryOpen, textAlign: TextAlign.center),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.unit * 2),
          ],
          _Step(
            number: isIOS ? 2 : 3,
            title: l10n.helpStepReopen,
            children: [Text(isIOS ? l10n.reopenNoteIos : l10n.reopenNote)],
          ),
          if (!isIOS) ...[
            const SizedBox(height: AppSpacing.unit * 2),
            _Step(
              number: 4,
              title: l10n.notifBrandsTitle,
              children: [
                Text(l10n.notifBrandsNote, style: theme.bodySmall),
                for (final (name, steps) in [
                  ('Samsung', l10n.notifSamsung),
                  ('Xiaomi / Redmi / POCO', l10n.notifXiaomi),
                  ('Oppo / Realme', l10n.notifOppo),
                  ('Huawei / Honor', l10n.notifHuawei),
                ])
                  ExpansionTile(
                    tilePadding: EdgeInsetsDirectional.zero,
                    childrenPadding: const EdgeInsetsDirectional.only(
                      bottom: 12,
                    ),
                    expandedAlignment: AlignmentDirectional.centerStart,
                    expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                    shape: const Border(),
                    collapsedShape: const Border(),
                    title: Text(name, style: theme.titleMedium),
                    children: [Text(steps)],
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// A numbered card of the checklist.
class _Step extends ConsumerWidget {
  const _Step({
    required this.number,
    required this.title,
    required this.children,
  });

  final int number;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final theme = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    border: Border.all(color: colors.gold),
                    borderRadius: BorderRadius.circular(AppRadius.small),
                  ),
                  child: Text(
                    ref.watch(settingsProvider).number(number),
                    style: theme.labelLarge?.copyWith(color: colors.gold),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(title, style: theme.titleLarge)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }
}
