import 'package:adhkari/core/quran.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The verse to follow along, such as the one being recited, or null. While it
/// is set, the reader highlights it and keeps it in view.
final followedVerseProvider = NotifierProvider<FollowedVerse, VerseRef?>(
  FollowedVerse.new,
);

class FollowedVerse extends Notifier<VerseRef?> {
  @override
  VerseRef? build() => null;

  void follow(VerseRef? verse) => state = verse;
}
