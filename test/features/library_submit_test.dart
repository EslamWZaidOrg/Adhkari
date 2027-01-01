import 'dart:convert';
import 'dart:typed_data';

import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/online_library/submissions.dart';
import 'package:adhkari/features/stats/popular.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';
import '../support/library.dart';

class FakeSender implements SubmissionSender {
  SubmitProblem? problem;
  final sent = <({Map<String, Object?> fields, Uint8List? picture})>[];

  @override
  Future<String> send(Map<String, Object?> fields, {Uint8List? picture}) async {
    if (problem case final p?) throw SubmitException(p);
    sent.add((fields: fields, picture: picture));
    return '00000000-0000-4000-8000-00000000000${sent.length}';
  }
}

void main() {
  setUpAll(loadAppFonts);

  final ar = lookupAppLocalizations(const Locale('ar'));

  test('a JPEG loses its EXIF and keeps the rest', () {
    final jpeg = Uint8List.fromList([
      0xff, 0xd8, //
      0xff, 0xe0, 0x00, 0x04, 1, 2, // kept
      0xff, 0xe1, 0x00, 0x05, 9, 9, 9, // EXIF
      0xff, 0xda, 0x00, 0x02, 7, 0xff, 0xd9,
    ]);
    expect(stripJpegMetadata(jpeg), [
      0xff, 0xd8, //
      0xff, 0xe0, 0x00, 0x04, 1, 2,
      0xff, 0xda, 0x00, 0x02, 7, 0xff, 0xd9,
    ]);
    expect(stripJpegMetadata(dot), dot);
    // A length that runs past the end: left for the server to refuse.
    final broken = Uint8List.fromList([0xff, 0xd8, 0xff, 0xe1, 0xff, 0xff]);
    expect(stripJpegMetadata(broken), broken);
  });

  test('the answers of the server', () {
    const id = '00000000-0000-4000-8000-000000000001';
    expect(parseSubmitAnswer(201, '{"schema":1,"id":"$id"}'), id);
    SubmitProblem of(int status, String body) {
      try {
        parseSubmitAnswer(status, body);
      } on SubmitException catch (e) {
        return e.problem;
      }
      fail('accepted');
    }

    expect(of(429, '{"error":"too_many"}'), SubmitProblem.tooMany);
    expect(of(503, '{"error":"queue_full"}'), SubmitProblem.full);
    expect(of(503, '{"error":"off"}'), SubmitProblem.off);
    expect(of(507, '{"error":"storage_full"}'), SubmitProblem.full);
    expect(of(413, ''), SubmitProblem.picture);
    expect(of(500, 'not json'), SubmitProblem.server);
    expect(of(201, '{}'), SubmitProblem.server);
  });

  test('a picture goes as a form with its words', () {
    final body = latin1.decode(multipartBody('b', '{"a":1}', dot));
    expect(body, startsWith('--b\r\nContent-Disposition: form-data; '));
    expect(body, contains('name="fields"\r\n\r\n{"a":1}\r\n--b'));
    expect(body, contains('name="picture"'));
    expect(body, contains('Content-Type: image/png'));
    expect(body, endsWith('\r\n--b--\r\n'));
  });

  test('the picks of the owner beside what was counted', () {
    final board = parsePopularBoard(
      jsonEncode({
        'schema': 1,
        'items': [
          {'id': 'a', 'count': 9},
        ],
        'pinned': [
          {'id': 'lib:x', 'title': 'a title'},
          {'id': 'b'},
          {'id': 'no good'},
        ],
        'title': {'ar': 'عنوان تجريبي'},
      }),
    );
    expect(board.ids, ['a']);
    expect(board.pinned.map((p) => p.id), ['lib:x', 'b']);
    expect(board.pinned.first.title, 'a title');
    expect(board.titleAr, 'عنوان تجريبي');
    expect(board.titleEn, isNull);
    expect(parsePopularBoard('{"schema":1,"items":[]}').pinned, isEmpty);
    expect(parsePopularBoard('nonsense').ids, isEmpty);
  });

  Future<(TestApp, FakeSender, TestLibrary)> open(
    WidgetTester tester,
    String route,
  ) async {
    final library = TestLibrary();
    library.transport.pages['/v1/library?type=image'] = pageJson([
      itemJson('a'),
    ]);
    library.transport.pages['/v1/library'] = pageJson([itemJson('a')]);
    final sender = FakeSender();
    final app = TestApp(
      extra: [
        ...library.overrides,
        submissionSenderProvider.overrideWithValue(sender),
      ],
      settings: const AppSettings(onboarded: true),
    );
    await app.pump(tester);
    ProviderScope.containerOf(tester.element(find.byType(Scaffold).first))
        .read(routerProvider)
        .push(route)
        .ignore();
    await tester.pumpAndSettle();
    return (app, sender, library);
  }

  Future<void> reach(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      150,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .last,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('words are sent only with a source and the agreement', (
    tester,
  ) async {
    final (_, sender, _) = await open(tester, AppRoutes.onlineLibrary);
    await tester.tap(find.text(ar.olibAdd));
    await tester.pumpAndSettle();

    Finder field(String label) => find.widgetWithText(TextField, label);
    await reach(tester, field(ar.olibAddName));
    await tester.enterText(field(ar.olibAddName), 'test title');
    await reach(tester, field(ar.olibAddText));
    await tester.enterText(field(ar.olibAddText), 'test words');
    final send = find.text(ar.olibAddSend);
    await reach(tester, send);
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(find.text(ar.olibAddNeedSource), findsOneWidget);
    expect(sender.sent, isEmpty);

    await tester.drag(find.byType(ListView).last, const Offset(0, 300));
    await tester.pumpAndSettle();
    await reach(tester, field(ar.olibAddSource));
    await tester.enterText(field(ar.olibAddSource), 'test source');
    await reach(tester, find.byType(CheckboxListTile));
    await tester.tap(find.byType(Checkbox));
    await reach(tester, send);
    await tester.tap(send);
    await tester.pumpAndSettle();

    final fields = sender.sent.single.fields;
    expect(fields['kind'], 'text');
    expect(fields['type'], 'hadith');
    expect(fields['source'], 'test source');
    expect(fields['agree'], true);
    expect(sender.sent.single.picture, isNull);
    expect(find.text(ar.olibAddDone), findsOneWidget);
    await reach(tester, find.text(ar.olibStateWaiting));
    expect(find.text('test title'), findsOneWidget);
  });

  testWidgets('a picture is sent as chosen', (tester) async {
    final (app, sender, _) = await open(tester, AppRoutes.onlineAdd);
    app.platform.picture = dot;
    await tester.tap(find.text(ar.olibAddPicture));
    await tester.pumpAndSettle();
    await tester.tap(find.text(ar.olibAddChoose));
    await tester.pumpAndSettle();
    Finder field(String label) => find.widgetWithText(TextField, label);
    await reach(tester, field(ar.olibAddName));
    await tester.enterText(field(ar.olibAddName), 'test title');
    await reach(tester, field(ar.olibAddSource));
    await tester.enterText(field(ar.olibAddSource), 'test source');
    await reach(tester, find.byType(CheckboxListTile));
    await tester.tap(find.byType(Checkbox));
    await reach(tester, find.text(ar.olibAddSend));
    await tester.tap(find.text(ar.olibAddSend));
    await tester.pumpAndSettle();
    expect(sender.sent.single.fields['kind'], 'image');
    expect(sender.sent.single.fields.containsKey('type'), isFalse);
    expect(sender.sent.single.picture, dot);
  });

  testWidgets('what was sent shows what became of it', (tester) async {
    final db = memoryDatabase();
    const a = '00000000-0000-4000-8000-00000000000a';
    const b = '00000000-0000-4000-8000-00000000000b';
    await db.writeValue(
      sentSubmissionsKey,
      jsonEncode([
        for (final id in [a, b])
          {'id': id, 'title': 'sent $id', 'at': '2026-03-01T00:00:00'},
      ]),
    );
    final library = TestLibrary();
    library.transport.pages['/v1/submissions?ids=$a%2C$b'] = jsonEncode({
      'schema': 1,
      'items': [
        {'id': a, 'state': 'approved', 'itemId': 'x'},
        {'id': b, 'state': 'rejected', 'reason': 'source'},
      ],
    });
    final app = TestApp(db: db, extra: library.overrides);
    await app.pump(tester);
    ProviderScope.containerOf(tester.element(find.byType(Scaffold).first))
        .read(routerProvider)
        .push(AppRoutes.onlineAdd)
        .ignore();
    await tester.pumpAndSettle();
    await reach(tester, find.text(ar.olibStatePublished));
    await reach(tester, find.text(ar.olibStateRejected(ar.olibWhySource)));
  });

  testWidgets('a problem with an item can be reported', (tester) async {
    final (_, sender, _) = await open(tester, AppRoutes.onlineLibrary);
    await tester.ensureVisible(find.text('title a'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('title a'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(ar.olibReport));
    await tester.tap(find.text(ar.olibReport));
    await tester.pumpAndSettle();
    await tester.tap(find.text(ar.olibReportSource));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(ar.olibReportSend));
    await tester.tap(find.text(ar.olibReportSend));
    await tester.pumpAndSettle();
    final fields = sender.sent.single.fields;
    expect(fields['kind'], 'report');
    expect(fields['itemId'], 'a');
    expect(fields['reason'], 'wrong_source');
    expect(find.text(ar.olibReportDone), findsOneWidget);
  });
}
