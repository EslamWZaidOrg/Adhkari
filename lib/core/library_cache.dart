import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the phone keeps of the library: the last answers, and the articles and
/// pictures that were opened. The least recently used goes first. The folder
/// is outside of backups. A failing disk only means that nothing is kept.
///
/// The files are small, so they are read and written directly.
class LibraryCache {
  /// With a null [folder] nothing is kept.
  LibraryCache(this.folder, {this.maxBytes = 100 * 1024 * 1024}) {
    _load();
  }

  final Directory? folder;
  final int maxBytes;

  final _entries = <String, _Entry>{};
  int _turn = 0;

  /// When the home screen last got news from the server.
  DateTime? _homeChecked;

  DateTime? get homeChecked => _homeChecked;
  set homeChecked(DateTime? time) {
    _homeChecked = time;
    _save();
  }

  int get size => _entries.values.fold(0, (sum, e) => sum + e.size);

  File _file(String name) => File('${folder!.path}/$name');

  static String _nameOf(String key) => '${sha256.convert(utf8.encode(key))}';

  Uint8List? read(String key) {
    final entry = _entries[key];
    if (entry == null) return null;
    try {
      final bytes = _file(_nameOf(key)).readAsBytesSync();
      entry.used = ++_turn;
      return bytes;
    } on FileSystemException {
      _entries.remove(key);
      return null;
    }
  }

  /// The tag of the server for what [read] gives, or null.
  String? etag(String key) => _entries[key]?.etag;

  void write(String key, Uint8List bytes, {String? etag}) {
    if (folder == null || bytes.length > maxBytes) return;
    try {
      folder!.createSync(recursive: true);
      _file(_nameOf(key)).writeAsBytesSync(bytes);
    } on FileSystemException {
      return;
    }
    _entries[key] = _Entry(bytes.length, ++_turn, etag);
    _evict();
    _save();
  }

  void remove(String key) {
    if (_entries.remove(key) == null) return;
    _delete(_nameOf(key));
    _save();
  }

  void clear() {
    _entries.clear();
    _homeChecked = null;
    try {
      if (folder?.existsSync() ?? false) folder!.deleteSync(recursive: true);
    } on FileSystemException {
      // What stays is forgotten.
    }
  }

  void _evict() {
    var total = size;
    if (total <= maxBytes) return;
    final oldest = _entries.keys.toList()
      ..sort((a, b) => _entries[a]!.used.compareTo(_entries[b]!.used));
    for (final key in oldest) {
      if (total <= maxBytes) break;
      total -= _entries.remove(key)!.size;
      _delete(_nameOf(key));
    }
  }

  void _delete(String name) {
    try {
      _file(name).deleteSync();
    } on FileSystemException {
      // Already gone.
    }
  }

  void _load() {
    if (folder == null) return;
    try {
      final data = jsonDecode(_file('index.json').readAsStringSync());
      _homeChecked = DateTime.tryParse(data['home'] as String? ?? '');
      for (final MapEntry(:key, :value)
          in (data['entries'] as Map<String, dynamic>).entries) {
        final entry = _Entry(
          value['size'] as int,
          value['used'] as int,
          value['etag'] as String?,
        );
        _entries[key] = entry;
        if (entry.used > _turn) _turn = entry.used;
      }
    } catch (_) {
      // No index yet, or a damaged one: start over, leaving no lost files.
      clear();
    }
  }

  void _save() {
    if (folder == null) return;
    try {
      folder!.createSync(recursive: true);
      _file('index.json').writeAsStringSync(
        jsonEncode({
          'home': _homeChecked?.toIso8601String(),
          'entries': {
            for (final MapEntry(:key, :value) in _entries.entries)
              key: {'size': value.size, 'used': value.used, 'etag': value.etag},
          },
        }),
      );
    } on FileSystemException {
      // Kept for this run only.
    }
  }
}

class _Entry {
  _Entry(this.size, this.used, this.etag);

  final int size;
  int used;
  final String? etag;
}

/// The folder of the cache, among the files that Android never backs up.
final libraryDirProvider = FutureProvider<Directory?>((ref) async {
  const channel = MethodChannel('adhkari/platform');
  try {
    final path = await channel.invokeMethod<String>('libraryDir');
    return path == null ? null : Directory(path);
  } on PlatformException {
    return null;
  } on MissingPluginException {
    return null;
  }
}, retry: (_, _) => null);

final libraryCacheProvider = FutureProvider<LibraryCache>(
  (ref) async => LibraryCache(await ref.watch(libraryDirProvider.future)),
  retry: (_, _) => null,
);
