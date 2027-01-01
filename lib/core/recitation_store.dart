/// The audio that the user downloaded, among the files of the app that are
/// never backed up: `<reading>/<surah>.mp3`, with the times of its verses next
/// to it. A download that is not finished ends in `.part` and is never played.
library;

import 'dart:convert';
import 'dart:io';

import 'package:adhkari/core/recitation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What is on the phone of one reading.
class StoredReading {
  const StoredReading(this.reading, this.surahs, this.partial, this.bytes);

  final int reading;

  /// The surahs that are whole, and those that are half there, in order.
  final List<int> surahs;
  final List<int> partial;
  final int bytes;
}

/// The files are few, so they are listed directly.
class RecitationStore {
  /// With a null [folder] nothing can be kept.
  RecitationStore(this.folder);

  final Directory? folder;

  static final _name = RegExp(r'^(\d{3})\.mp3(\.part)?$');

  File? _file(int reading, String name) =>
      folder == null ? null : File('${folder!.path}/$reading/$name');

  File? audio(int reading, int surah) =>
      _file(reading, Reading.fileName(surah));

  File? part(int reading, int surah) =>
      _file(reading, '${Reading.fileName(surah)}.part');

  File? _times(int reading, int surah) =>
      _file(reading, '${'$surah'.padLeft(3, '0')}.json');

  bool has(int reading, int surah) =>
      audio(reading, surah)?.existsSync() ?? false;

  bool hasPart(int reading, int surah) =>
      part(reading, surah)?.existsSync() ?? false;

  /// Makes the finished download playable.
  void finish(int reading, int surah) =>
      part(reading, surah)!.renameSync(audio(reading, surah)!.path);

  String? times(int reading, int surah) {
    try {
      return _times(reading, surah)?.readAsStringSync(encoding: utf8);
    } on FileSystemException {
      return null;
    }
  }

  void saveTimes(int reading, int surah, String json) {
    final file = _times(reading, surah);
    if (file == null) return;
    try {
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(json);
    } on FileSystemException {
      // Asked for again next time.
    }
  }

  /// Every reading with something on the phone.
  List<StoredReading> stored() {
    final root = folder;
    if (root == null || !root.existsSync()) return const [];
    final found = <StoredReading>[];
    for (final directory in root.listSync().whereType<Directory>()) {
      final id = int.tryParse(
        directory.uri.pathSegments.lastWhere((s) => s.isNotEmpty),
      );
      if (id == null) continue;
      final surahs = <int>[];
      final partial = <int>[];
      var bytes = 0;
      for (final file in directory.listSync().whereType<File>()) {
        bytes += file.lengthSync();
        final match = _name.firstMatch(file.uri.pathSegments.last);
        if (match == null) continue;
        (match[2] == null ? surahs : partial).add(int.parse(match[1]!));
      }
      if (surahs.isEmpty && partial.isEmpty) continue;
      found.add(StoredReading(id, surahs..sort(), partial..sort(), bytes));
    }
    return found..sort((a, b) => a.reading.compareTo(b.reading));
  }

  /// Removes one surah, or with no [surah] the whole reading.
  void delete(int reading, [int? surah]) {
    final root = folder;
    if (root == null) return;
    try {
      if (surah == null) {
        final directory = Directory('${root.path}/$reading');
        if (directory.existsSync()) directory.deleteSync(recursive: true);
        return;
      }
      for (final file in [
        audio(reading, surah)!,
        part(reading, surah)!,
        _times(reading, surah)!,
      ]) {
        if (file.existsSync()) file.deleteSync();
      }
    } on FileSystemException {
      // What stays is listed again.
    }
  }
}

final recitationStoreProvider = FutureProvider<RecitationStore>((ref) async {
  const channel = MethodChannel('adhkari/platform');
  try {
    final path = await channel.invokeMethod<String>('recitationsDir');
    return RecitationStore(path == null ? null : Directory(path));
  } on PlatformException {
    return RecitationStore(null);
  } on MissingPluginException {
    return RecitationStore(null);
  }
}, retry: (_, _) => null);
