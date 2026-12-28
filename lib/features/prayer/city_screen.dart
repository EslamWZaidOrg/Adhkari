import 'dart:convert';

import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/tokens.dart';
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
  String _query = '';
  List<City>? _suggested;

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
    final list = ref.watch(cityListProvider).value;
    final found = list == null
        ? const <City>[]
        : _query.trim().isEmpty
        ? _suggested ??= nearbyFirst(list.cities, ref.read(clockProvider)())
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
            child: TextField(
              onChanged: (text) => setState(() => _query = text),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                labelText: l10n.citySearch,
                prefixIcon: const Icon(Icons.search),
              ),
            ),
          ),
          Expanded(
            child: list == null
                ? const Center(child: CircularProgressIndicator())
                : found.isEmpty
                ? SingleChildScrollView(child: EmptyNote(l10n.cityNotFound))
                : ListView.builder(
                    itemCount: found.length,
                    itemBuilder: (context, i) {
                      final city = found[i];
                      final country = list.countryName(city, english: english);
                      return ListTile(
                        title: Text(l10n.cityName(city)),
                        subtitle: country.isEmpty ? null : Text(country),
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
