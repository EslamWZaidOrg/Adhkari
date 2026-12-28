import 'package:adhkari/core/content.dart';

/// Time to read [dhikr] with all its repetitions.
Duration readingTime(Dhikr dhikr, double secondsPerWord) => Duration(
  milliseconds: (dhikr.words.length * dhikr.repeat * secondsPerWord * 1000)
      .round(),
);

Duration totalReadingTime(Iterable<Dhikr> adhkar, double secondsPerWord) =>
    adhkar.fold(
      Duration.zero,
      (sum, d) => sum + readingTime(d, secondsPerWord),
    );

/// True when a human reviewer has set priorities, which the time-limited wird
/// depends on.
bool canLimitTime(List<Dhikr> wird) => wird.any((d) => d.priority != null);

/// Picks the most important adhkar that fit in [limit], in reading order.
/// Repetitions are never reduced; only the number of adhkar is.
List<Dhikr> selectForTime(
  List<Dhikr> wird,
  Duration limit,
  double secondsPerWord,
) {
  final ranked = wird.where((d) => d.priority != null).toList()
    ..sort((a, b) {
      final byPriority = a.priority!.compareTo(b.priority!);
      return byPriority != 0 ? byPriority : a.order.compareTo(b.order);
    });
  final picked = <Dhikr>{};
  var used = Duration.zero;
  for (final dhikr in ranked) {
    final time = readingTime(dhikr, secondsPerWord);
    if (used + time <= limit) {
      picked.add(dhikr);
      used += time;
    }
  }
  if (picked.isEmpty && ranked.isNotEmpty) picked.add(ranked.first);
  return [
    for (final d in wird)
      if (picked.contains(d)) d,
  ];
}

/// Moves the learned speed towards what was just measured. Pauses and
/// accidental double taps are ignored.
double adaptPace(double secondsPerWord, int words, Duration elapsed) {
  if (words == 0) return secondsPerWord;
  final measured = elapsed.inMilliseconds / 1000 / words;
  if (measured < secondsPerWord / 4 || measured > secondsPerWord * 4) {
    return secondsPerWord;
  }
  return (secondsPerWord * 0.9 + measured * 0.1).clamp(0.1, 3.0);
}
