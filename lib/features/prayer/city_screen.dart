import 'dart:convert';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/governorates.dart';
import 'package:adhkari/core/location.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/library/library_screen.dart';
import 'package:adhkari/features/prayer/locate.dart';
import 'package:adhkari/features/prayer/time_zones.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Read only when the user looks for a city, and dropped afterwards.
final cityListProvider = FutureProvider.autoDispose<CityList>((ref) async {
  final bytes = await rootBundle.load('assets/cities.tsv');
  return CityList.parse(utf8.decode(Uint8List.sublistView(bytes)));
});

class CityScreen extends ConsumerStatefulWidget {
  const CityScreen({super.key});

  @override
  ConsumerState<CityScreen> createState() => _CityScreenState();
}

class _CityScreenState extends ConsumerState<CityScreen> {
  final _search = TextEditingController();
  String _query = '';
  List<City>? _abroad;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _choose(City city) async {
    final change = ref
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(prayer: relocate(s.prayer, city)));
    context.pop();
    await change;
  }

  /// The rows of the list: headings and cities.
  List<Object> _rows(CityList list, AppLocalizations l10n, City? chosen) {
    if (_query.trim().isNotEmpty) return list.search(_query);
    return [
      l10n.locGovernorates,
      for (final (_, city) in list.capitals) city,
      l10n.locOtherEgypt,
      ...list.otherEgyptian,
      l10n.locAbroad,
      ..._abroad ??= _withChosenFirst(
        nearbyFirst(list.abroad, ref.read(clockProvider)()),
        chosen,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final english =
        ref.watch(settingsProvider.select((s) => s.language)) ==
        AppLanguage.english;
    final chosen = ref.watch(settingsProvider.select((s) => s.prayer?.city));
    final list = ref.watch(cityListProvider).value;
    final browsing = _query.trim().isEmpty;
    final rows = list == null ? const <Object>[] : _rows(list, l10n, chosen);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.chooseCity)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.screenMargin,
              vertical: AppSpacing.unit,
            ),
            child: AppSearchField(
              controller: _search,
              hint: l10n.citySearch,
              clearTooltip: l10n.clearSearch,
              onChanged: (text) => setState(() => _query = text),
            ),
          ),
          Expanded(
            child: list == null
                ? const Center(child: CircularProgressIndicator())
                : rows.isEmpty
                ? SingleChildScrollView(child: EmptyNote(l10n.cityNotFound))
                : ListView.builder(
                    padding: EdgeInsetsDirectional.only(
                      bottom: 24 + MediaQuery.paddingOf(context).bottom,
                    ),
                    itemCount: rows.length + (browsing ? 1 : 0),
                    itemBuilder: (context, i) {
                      // The quickest way is the first thing in the list.
                      if (browsing && i == 0) return _Locate(context.pop);
                      final row = rows[browsing ? i - 1 : i];
                      if (row is! City) return _Heading(row as String);
                      final governorate = list.governorateOf(row);
                      final city = l10n.cityName(row);
                      final name = governorate == null
                          ? city
                          : _governorateName(governorate, english);
                      return _CityRow(
                        name: name,
                        // Under an Egyptian heading the country says
                        // nothing new.
                        detail: governorate == null
                            ? browsing && row.country == egyptCode
                                  ? ''
                                  : list.countryName(row, english: english)
                            : city == name
                            ? ''
                            : city,
                        selected: _isSame(row, chosen),
                        onTap: () => _choose(row),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

String _governorateName(Governorate governorate, bool english) =>
    english ? governorate.en : governorate.ar;

/// The chosen city leads the cities abroad, where its mark can be seen.
List<City> _withChosenFirst(List<City> cities, City? chosen) => [
  ...cities.where((c) => _isSame(c, chosen)),
  ...cities.where((c) => !_isSame(c, chosen)),
];

bool _isSame(City city, City? other) =>
    other != null &&
    !other.located &&
    city.name == other.name &&
    city.country == other.country &&
    city.latitude == other.latitude &&
    city.longitude == other.longitude;

class _Locate extends StatelessWidget {
  const _Locate(this.onFound);

  final VoidCallback onFound;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.screenMargin,
        AppSpacing.unit,
        AppSpacing.screenMargin,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LocateButton(onFound: onFound),
          const SizedBox(height: 8),
          Text(
            l10n.locPrivacy,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(
      AppSpacing.screenMargin,
      20,
      AppSpacing.screenMargin,
      4,
    ),
    child: SectionHeader(text),
  );
}

class _CityRow extends StatelessWidget {
  const _CityRow({
    required this.name,
    required this.detail,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final String detail;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.screenMargin,
        ),
        minTileHeight: 64,
        selected: selected,
        selectedColor: colors.text,
        selectedTileColor: colors.gold.withValues(alpha: 0.08),
        title: Text(
          name,
          style: theme.titleMedium?.copyWith(
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
        subtitle: detail.isEmpty ? null : Text(detail, style: theme.bodySmall),
        trailing: selected ? Icon(AppIcons.check, color: colors.gold) : null,
        onTap: onTap,
      ),
    );
  }
}
