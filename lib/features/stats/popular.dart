import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/library_api.dart';
import 'package:adhkari/features/online_library/library_repository.dart';
import 'package:adhkari/features/stats/usage_counts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The ids of what people share most, as last heard. Empty without a library.
final popularProvider = FutureProvider<List<String>>((ref) async {
  final transport = ref.watch(libraryTransportProvider);
  final base = ref.watch(libraryBaseProvider);
  if (transport == null || base == null) return const [];
  return fetchPopular(ref.watch(databaseProvider), transport, base);
}, retry: (_, _) => null);
