import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/library/library_screen.dart';
import 'package:adhkari/features/my_wird/my_wird_controller.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The start of a text, for choosing and ordering. Large text gets one line
/// less, to keep more than one card in view.
class DhikrPreview extends ConsumerWidget {
  const DhikrPreview(this.dhikr, {this.occasion, super.key});

  final Dhikr dhikr;
  final String? occasion;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final senior = ref.watch(settingsProvider.select((s) => s.seniorMode));
    final colors = context.colors;
    final occasion = this.occasion;
    final large = MediaQuery.textScalerOf(context).scale(16) > 21;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (occasion != null) ...[
          Text(
            occasion,
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(color: colors.gold),
          ),
          const SizedBox(height: 4),
        ],
        Text(
          dhikr.text.replaceAll('\n', ' '),
          textDirection: TextDirection.rtl,
          maxLines: large ? 2 : 3,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: dhikr.isQuran ? AppFonts.quran : AppFonts.dhikr,
            fontSize: senior ? 24 : 20,
            height: dhikr.isQuran ? 2.3 : 2,
            color: colors.text,
          ),
        ),
      ],
    );
  }
}

/// A heading or a dhikr of the picker.
typedef _Row = ({String? heading, Dhikr? dhikr});

/// Picks adhkar of the library for the wird of the user, several at a time.
class AddAdhkarScreen extends ConsumerStatefulWidget {
  const AddAdhkarScreen({super.key});

  @override
  ConsumerState<AddAdhkarScreen> createState() => _AddAdhkarScreenState();
}

class _AddAdhkarScreenState extends ConsumerState<AddAdhkarScreen> {
  final _query = TextEditingController();

  /// In the order they were picked, which is the order they are added in.
  final _picked = <String>{};
  bool _saving = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  /// Every counted dhikr once, under the first wird or chapter that has it.
  List<_Row> _browse(ContentLibrary content, AppLocalizations l10n) {
    final seen = <String>{};
    final rows = <_Row>[];
    void section(String name, List<Dhikr> adhkar) {
      final fresh = [
        for (final d in adhkar)
          if (d.isCounted && seen.add(d.id)) d,
      ];
      if (fresh.isEmpty) return;
      rows.add((heading: name, dhikr: null));
      rows.addAll([for (final d in fresh) (heading: null, dhikr: d)]);
    }

    for (final kind in WirdKind.values) {
      section(l10n.wirdName(kind), content.of(kind));
    }
    // The selection of the best repeats the other chapters, so it comes last.
    for (final chapter in [...shareableChapters.skip(1), ...Chapter.values]) {
      if (chapter == Chapter.best) continue;
      section(l10n.chapterName(chapter), content.inChapter(chapter));
    }
    section(l10n.chapterName(Chapter.best), content.inChapter(Chapter.best));
    return rows;
  }

  void _toggle(String id) => setState(() {
    if (!_picked.remove(id)) _picked.add(id);
  });

  Future<void> _add() async {
    // A second tap while the first one is stored does nothing.
    if (_saving) return;
    _saving = true;
    final content = ref.read(contentProvider);
    await ref.read(databaseProvider).addToMyWird([
      for (final id in _picked)
        if (content.byId(id) case final dhikr?) (id, dhikr.repeat),
    ]);
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final content = ref.watch(contentProvider);
    final number = ref.watch(settingsProvider).number;
    final inWird = {
      for (final i in ref.watch(myWirdItemsProvider).value ?? const [])
        i.dhikrId,
    };
    final query = _query.text.trim();
    final List<_Row> rows = query.isEmpty
        ? _browse(content, l10n)
        : [
            for (final d in content.search(query))
              if (d.isCounted) (heading: null, dhikr: d),
          ];
    return Scaffold(
      appBar: AppBar(title: Text(l10n.pickAdhkar)),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.screenMargin,
                vertical: AppSpacing.unit,
              ),
              child: AppSearchField(
                controller: _query,
                hint: l10n.searchHint,
                clearTooltip: l10n.clearSearch,
                onChanged: (_) => setState(() {}),
              ),
            ),
            Expanded(
              child: rows.isEmpty
                  ? SingleChildScrollView(
                      child: EmptyNote(
                        l10n.noResults,
                        icon: AppIcons.noResults,
                      ),
                    )
                  : ListView.builder(
                      // A new search starts at its top.
                      key: ValueKey(query),
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        AppSpacing.screenMargin,
                        AppSpacing.unit,
                        AppSpacing.screenMargin,
                        AppSpacing.unit * 2,
                      ),
                      itemCount: rows.length,
                      itemBuilder: (context, i) {
                        final (:heading, :dhikr) = rows[i];
                        return Padding(
                          padding: const EdgeInsetsDirectional.only(bottom: 12),
                          child: dhikr == null
                              ? SectionHeader(heading!)
                              : _PickCard(
                                  dhikr,
                                  key: ValueKey(dhikr.id),
                                  inWird: inWird.contains(dhikr.id),
                                  picked: _picked.contains(dhikr.id),
                                  onTap: () => _toggle(dhikr.id),
                                ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpacing.screenMargin,
            vertical: AppSpacing.unit,
          ),
          child: FilledButton(
            onPressed: _picked.isEmpty ? null : _add,
            child: Text(
              _picked.isEmpty
                  ? l10n.myWirdAdd
                  : l10n.addPicked(number(_picked.length)),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}

class _PickCard extends ConsumerWidget {
  const _PickCard(
    this.dhikr, {
    required this.inWird,
    required this.picked,
    required this.onTap,
    super.key,
  });

  final Dhikr dhikr;
  final bool inWird;
  final bool picked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final theme = Theme.of(context).textTheme;
    final checked = picked || inWird;
    return MergeSemantics(
      child: Semantics(
        checked: checked,
        enabled: !inWird,
        child: AppCard(
          // A second border besides the mark, never the color alone.
          variant: picked ? AppCardVariant.outlined : AppCardVariant.plain,
          onTap: inWird ? null : onTap,
          padding: const EdgeInsetsDirectional.fromSTEB(6, 12, 16, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: IgnorePointer(
                  child: Checkbox(
                    value: checked,
                    onChanged: inWird ? null : (_) {},
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DhikrPreview(dhikr, occasion: l10n.occasionOf(dhikr)),
                    const SizedBox(height: AppSpacing.unit / 2),
                    Text(
                      [
                        l10n.timesOf(dhikr.repeat, settings),
                        if (inWird) l10n.inMyWird,
                      ].join(' · '),
                      style: theme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
