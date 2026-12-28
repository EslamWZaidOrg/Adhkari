import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/features/suggestions/rotation.dart';
import 'package:adhkari/features/suggestions/suggestion_pool.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Where the rotation is kept.
const rotationKey = 'suggestion';

/// The current suggestion of the welcome card and of the home screen. Null
/// when the content has nothing to suggest.
final suggestionProvider = AsyncNotifierProvider<SuggestionController, Dhikr?>(
  SuggestionController.new,
);

class SuggestionController extends AsyncNotifier<Dhikr?> {
  late Rotation _rotation;
  late List<Dhikr> _pool;

  /// The current one was only just chosen and has not been shown before.
  bool _fresh = false;

  @override
  Future<Dhikr?> build() async {
    final db = ref.watch(databaseProvider);
    _pool = suggestionPool(ref.watch(contentProvider));
    _rotation =
        Rotation.parse(await db.readValue(rotationKey)) ??
        Rotation(
          seed: ref.read(clockProvider)().microsecondsSinceEpoch & 0x7fffffff,
        );
    final current = _pool.where((d) => d.id == _rotation.current).firstOrNull;
    _fresh = current == null;
    return current ?? await _advance();
  }

  /// The suggestion of a new opening of the app.
  Future<Dhikr?> enter() async {
    await future;
    if (!_fresh) return next();
    _fresh = false;
    return state.value;
  }

  Future<Dhikr?> next() async {
    await future;
    _fresh = false;
    final dhikr = await _advance();
    state = AsyncData(dhikr);
    return dhikr;
  }

  Future<Dhikr?> _advance() async {
    _rotation = _rotation.next(_pool);
    await ref
        .read(databaseProvider)
        .writeValue(rotationKey, _rotation.encode());
    return _pool.where((d) => d.id == _rotation.current).firstOrNull;
  }
}
