import 'dart:ui' as ui;

import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/share_text.dart';
import 'package:adhkari/features/share/share_card.dart';
import 'package:adhkari/features/share/share_frames.dart';
import 'package:adhkari/features/share/share_sheet.dart';
import 'package:adhkari/features/share/share_split.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

const _english = AppSettings(
  language: AppLanguage.english,
  share: SharePrefs(virtue: true),
);
const _arabic = AppSettings(share: SharePrefs(virtue: true));

/// Records of the content put together, so that no Status can hold them.
/// Every word is still from a record.
Dhikr _joined(List<Dhikr> records) => Dhikr(
  id: 'joined',
  kinds: const {},
  order: 0,
  text: records.map((d) => d.text).join('\n'),
  quranRefs: [for (final d in records) ...d.quranRefs],
  repeat: 1,
  reviewed: false,
  source: records.first.source,
  grade: records.first.grade,
  gradeBy: records.first.gradeBy,
);

List<Dhikr> _longest(bool quran) =>
    devContent.adhkar.where((d) => d.isQuran == quran).toList()
      ..sort((a, b) => b.text.length - a.text.length);

final _longText = _joined(_longest(false).take(3).toList());
final _longVerses = _joined(_longest(true).take(4).toList());

/// The parts of the pages, in order, are the whole text.
void _expectWhole(List<ShareFrame> frames, String id) {
  String join(String? whole, ShareRange? Function(SharePage) range) => [
    for (final f in frames)
      if (range(f.page) case final r?) whole!.substring(r.start, r.end),
  ].join();

  final data = frames.first.data;
  expect(join(data.dhikr.text, (p) => p.text), data.dhikr.text, reason: id);
  expect(
    join(data.translation, (p) => p.translation),
    data.translation ?? '',
    reason: id,
  );
  expect(join(data.virtue, (p) => p.virtue), data.virtue ?? '', reason: id);
}

/// Draws [frame] and expects every text inside the safe area, whole.
Future<void> _expectFits(WidgetTester tester, ShareFrame frame) async {
  for (final look in ShareLook.values) {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(),
          child: Align(
            alignment: Alignment.topLeft,
            child: ShareCard.of(frame, look: look),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull, reason: look.name);
    final card = tester.getRect(find.byType(ShareCard));
    final safe = frame.format == ShareFormat.story
        ? const Rect.fromLTRB(
            100,
            storySafeTop,
            980,
            storyHeight - storySafeBottom,
          )
        : Rect.fromLTRB(100, 100, 980, card.height - 100);
    for (final element
        in find
            .descendant(
              of: find.byType(ShareCard),
              matching: find.byType(RichText),
            )
            .evaluate()) {
      final paragraph = element.renderObject! as RenderParagraph;
      final rect = paragraph.localToGlobal(Offset.zero) & paragraph.size;
      expect(
        safe.expandToInclude(rect),
        safe,
        reason: '${frame.data.dhikr.id} ${look.name} $rect',
      );
    }
  }
}

void main() {
  setUpAll(loadAppFonts);

  group('where a text is cut', () {
    test('the pieces of every record are its text again', () {
      for (final d in devContent.adhkar) {
        for (final tier in SplitTier.values) {
          final pieces = splitDhikr(d, tier);
          expect(pieces.join(), d.text, reason: d.id);
          for (final other in [d.english?.text, d.shownVirtue]) {
            if (other == null) continue;
            expect(splitPhrases(other, tier).join(), other, reason: d.id);
          }
        }
      }
    });

    test('verses only where one ends, other texts only after punctuation', () {
      final mark = RegExp(r'''[.!?;؟؛,،:][\])}﴾"'»”’]*\s+$|\n\s*$''');
      for (final d in [...devContent.adhkar, _longText, _longVerses]) {
        final pieces = splitDhikr(d);
        var at = 0;
        for (final piece in pieces.take(pieces.length - 1)) {
          at += piece.length;
          if (d.isQuran) {
            expect(piece, endsWith('\n'), reason: d.id);
            final line = '\n'.allMatches(d.text.substring(0, at)).length - 1;
            expect(d.endsVerse(line), isTrue, reason: d.id);
          } else {
            expect(piece, matches(mark), reason: '${d.id}: $piece');
            final before = d.text.substring(0, at);
            for (final (open, close) in [('{', '}'), ('(', ')'), ('﴿', '﴾')]) {
              expect(
                open.allMatches(before).length,
                lessThanOrEqualTo(close.allMatches(before).length),
                reason: d.id,
              );
            }
          }
        }
      }
    });
  });

  group('the pages', () {
    for (final (name, settings) in [
      ('Arabic', _arabic),
      ('English', _english),
    ]) {
      testWidgets('every record in $name is drawn whole, or becomes a post', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(1080, 6000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        for (final d in devContent.adhkar) {
          final data = shareCardData(d, settings);
          for (final large in [false, true]) {
            final story = planShare(data, ShareFormat.story, large: large);
            final frames =
                story ?? planShare(data, ShareFormat.post, large: large)!;
            expect(frames.length, lessThanOrEqualTo(maxSharePages));
            _expectWhole(frames, d.id);
          }
        }
        // The longest of the content, as it is drawn.
        final longest = [...devContent.adhkar]
          ..sort(
            (a, b) =>
                (b.text.length + (b.english?.text?.length ?? 0)) -
                (a.text.length + (a.english?.text?.length ?? 0)),
          );
        for (final d in longest.take(8)) {
          final data = shareCardData(d, settings);
          for (final format in ShareFormat.values) {
            for (final frame in planShare(data, format)!) {
              await _expectFits(tester, frame);
            }
          }
        }
      });
    }

    for (final (name, dhikr) in [
      ('a long text', _longText),
      ('many verses', _longVerses),
    ]) {
      testWidgets('$name becomes a numbered series with the credits', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(1080, 6000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final data = shareCardData(dhikr, const AppSettings());
        expect(storyFontSize(data), isNull);
        final frames = planShare(data, ShareFormat.story)!;
        expect(frames.length, greaterThan(1));
        _expectWhole(frames, name);
        for (final (i, frame) in frames.indexed) {
          expect(frame.label, pageLabelOf(i + 1, frames.length));
          expect(frame.fontSize, greaterThanOrEqualTo(storyMinFontSize));
          await _expectFits(tester, frame);
          final shown = find
              .descendant(
                of: find.byType(ShareCard),
                matching: find.byType(RichText),
              )
              .evaluate()
              .map((e) => (e.widget as RichText).text.toPlainText())
              .join('\n');
          expect(shown, contains(frame.label!));
          expect(shown, contains(data.attribution));
          for (final site in creditsOf(dhikr)) {
            expect(shown, contains(site));
          }
          for (final reference in data.references) {
            expect(shown, contains(reference));
          }
        }
      });
    }

    test('options add and remove lines', () {
      final d = devContent.adhkar.firstWhere(
        (d) =>
            d.shownVirtue != null &&
            d.occasion != null &&
            d.isCounted &&
            d.repeat > 1,
      );
      final all = shareCardData(
        d,
        const AppSettings(share: SharePrefs(virtue: true)),
      );
      expect(all.virtue, d.shownVirtue);
      expect(all.occasion, d.occasion);
      expect(all.repeatLabel, isNotNull);
      final none = shareCardData(
        d,
        const AppSettings(
          share: SharePrefs(virtue: false, times: false, occasion: false),
        ),
      );
      expect(
        (none.virtue, none.occasion, none.repeatLabel),
        (null, null, null),
      );
      expect(none.attribution, all.attribution);
      expect(none.site, all.site);
    });

    test('the virtue stays off when it would make the text small', () {
      for (final d in devContent.adhkar) {
        final virtue = d.shownVirtue;
        if (virtue == null) continue;
        final data = shareCardData(d, const AppSettings());
        final size = storyFontSize(data.withVirtue(virtue));
        expect(data.virtue, (size ?? 0) >= 48 ? virtue : null, reason: d.id);
      }
    });

    test('the translation is shown to English readers only', () {
      final d = devContent.adhkar.firstWhere((d) => d.english?.text != null);
      expect(shareCardData(d, _english).translation, d.english!.text);
      expect(shareCardData(d, _arabic).translation, isNull);
    });
  });

  group('the settings', () {
    test('a file without the share choices still loads', () {
      final old = const AppSettings().toJson()..remove('share');
      final loaded = AppSettings.fromJson(old).share;
      expect(loaded.look, isNull);
      expect(loaded.format, ShareFormat.story);
      expect(loaded.virtue, isNull);
      expect(
        (loaded.times, loaded.occasion, loaded.withText),
        (true, true, false),
      );
      final damaged = AppSettings.fromJson({
        'share': {'look': 3, 'format': 'poster', 'times': 'yes'},
      }).share;
      expect(damaged.look, isNull);
      expect(damaged.format, ShareFormat.story);
      expect(damaged.times, isTrue);
    });

    test('every choice is kept', () {
      const prefs = SharePrefs(
        look: 'sand',
        format: ShareFormat.post,
        virtue: false,
        times: false,
        occasion: false,
        source: false,
        grade: false,
        verses: false,
        translation: false,
        appName: false,
        withText: true,
      );
      final loaded = AppSettings.fromJson(
        const AppSettings(share: prefs).toJson(),
      ).share;
      expect(loaded.toJson(), prefs.toJson());
    });
  });

  testWidgets('nothing is drawn behind the text of any look', (tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    // The column of the texts, inside the safe area of each size.
    for (final (story, size, area) in [
      (true, const Size(1080, 1920), const Rect.fromLTRB(116, 250, 964, 1620)),
      (false, const Size(1080, 1350), const Rect.fromLTRB(116, 156, 964, 1228)),
    ]) {
      for (final look in ShareLook.values) {
        // A post in the arched look has more room above its text.
        final top = area.top + (story ? 0 : look.postHeadroom);
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Align(
              alignment: Alignment.topLeft,
              child: RepaintBoundary(
                key: key,
                child: SizedBox.fromSize(
                  size: size,
                  child: ShareBackdrop(
                    style: look.frame,
                    colors: look.colors,
                    story: story,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage();
          final pixels = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          // A gradient runs down, so every row is of one color, give or take
          // the dithering of the engine.
          for (var y = top.toInt(); y < area.bottom; y++) {
            final first = (y * 1080 + area.left.toInt()) * 4;
            for (var x = area.left.toInt(); x < area.right; x++) {
              final here = (y * 1080 + x) * 4;
              for (var channel = 0; channel < 3; channel++) {
                final off =
                    pixels.getUint8(here + channel) -
                    pixels.getUint8(first + channel);
                if (off.abs() > 3) {
                  fail('${look.name}, story $story: ornament at $x, $y');
                }
              }
            }
          }
          image.dispose();
        });
      }
    }
  });
}
