import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Brings reminders and the home screen widget in line with the stored data.
/// Overridden in main(); does nothing in tests.
final syncProvider = Provider<Future<void> Function()>((ref) => () async {});
