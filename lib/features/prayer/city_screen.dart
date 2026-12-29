import 'dart:convert';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/library/library_screen.dart';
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
  List<City>? _suggested;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _choose(City city) async {
    final change = ref
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(prayer: PrayerSettings.forCity(city)));
    context.pop();
    await change;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final english =
        ref.watch(settingsProvider.select((s) => s.language)) ==
        AppLanguage.english;
    final chosen = ref.watch(settingsProvider.select((s) => s.prayer?.city));
    final list = ref.watch(cityListProvider).value;
    final found = list == null
        ? const <City>[]
        : _query.trim().isEmpty
        ? _suggested ??= _withChosenFirst(
            nearbyFirst(list.cities, ref.read(clockProvider)()),
            chosen,
          )
        : list.search(_query);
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
                : found.isEmpty
                ? SingleChildScrollView(child: EmptyNote(l10n.cityNotFound))
                : ListView.separated(
                    padding: const EdgeInsetsDirectional.only(bottom: 24),
                    itemCount: found.length,
                    separatorBuilder: (_, _) => const Divider(
                      height: 1,
                      indent: AppSpacing.screenMargin,
                      endIndent: AppSpacing.screenMargin,
                    ),
                    itemBuilder: (context, i) {
                      final city = found[i];
                      return _CityRow(
                        name: l10n.cityName(city),
                        country: list.countryName(city, english: english),
                        selected: _isSame(city, chosen),
                        onTap: () => _choose(city),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// The chosen city leads the suggestions, where its mark can be seen.
List<City> _withChosenFirst(List<City> cities, City? chosen) => [
  ...cities.where((c) => _isSame(c, chosen)),
  ...cities.where((c) => !_isSame(c, chosen)),
];

bool _isSame(City city, City? other) =>
    other != null &&
    city.name == other.name &&
    city.country == other.country &&
    city.latitude == other.latitude &&
    city.longitude == other.longitude;

class _CityRow extends StatelessWidget {
  const _CityRow({
    required this.name,
    required this.country,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final String country;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ListTile(
      selected: selected,
      selectedColor: colors.text,
      selectedTileColor: colors.gold.withValues(alpha: 0.08),
      title: Text(
        name,
        style: selected ? const TextStyle(fontWeight: FontWeight.w600) : null,
      ),
      subtitle: country.isEmpty ? null : Text(country),
      trailing: selected ? Icon(AppIcons.check, color: colors.gold) : null,
      onTap: onTap,
    );
  }
}
