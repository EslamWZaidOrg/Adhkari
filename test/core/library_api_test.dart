import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:adhkari/core/library_api.dart';
import 'package:adhkari/core/library_cache.dart';
import 'package:adhkari/features/online_library/library_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/library.dart';

Matcher problem(LibraryProblem expected) => throwsA(
  isA<LibraryException>().having((e) => e.problem, 'problem', expected),
);

void main() {
  final base = Uri.parse(testLibrary);
  const all = (kind: null, category: null);

  group('the address', () {
    test('is https, or this machine in a debug build', () {
      expect(libraryBaseOf(null), isNull);
      // The one of the app: usable, and written as the server writes it.
      expect(libraryBaseOf(libraryUrl, debug: false).toString(), libraryUrl);
      expect(libraryBaseOf('https://a.org/'), Uri.parse('https://a.org'));
      expect(libraryBaseOf('http://a.org'), isNull);
      expect(libraryBaseOf('ftp://a.org'), isNull);
      expect(libraryBaseOf('https://u@a.org'), isNull);
      expect(libraryBaseOf('http://10.0.2.2:8787'), isNotNull);
      expect(libraryBaseOf('http://10.0.2.2:8787', debug: false), isNull);
    });

    test('keeps every request on one server', () {
      expect(isLibraryUrl(base, Uri.parse('$testLibrary/media/x')), isTrue);
      for (final other in [
        'http://library.example.org/x',
        'https://library.example.org.evil.org/x',
        'https://library.example.org:444/x',
        'https://a@library.example.org/x',
      ]) {
        expect(isLibraryUrl(base, Uri.parse(other)), isFalse, reason: other);
      }
      expect(
        '${libraryPageUrl(base, (kind: LibraryKind.image, category: 'a'))}',
        '$testLibrary/v1/library?type=image&category=a',
      );
      expect('${libraryPageUrl(base, all)}', '$testLibrary/v1/library');
    });
  });

  group('reading', () {
    test('leaves damaged items out and ignores what it does not know', () {
      final page = parseLibraryPage(
        pageJson(
          [
            itemJson('a')..['surprise'] = 1,
            'nonsense',
            itemJson('b')..remove('title'),
            itemJson('c', type: 'video'),
            itemJson('../d'),
            itemJson('e')..['image'] = null,
            itemJson('f')
              ..['image'] = imageJson(dot, base: 'https://elsewhere.org'),
            itemJson('g', type: 'article'),
          ],
          next: 'n',
          categories: [
            {'id': 'k', 'nameAr': 'قسم', 'nameEn': 'Part'},
            {'id': ''},
          ],
        ),
        base,
      );
      expect(page.items.map((i) => i.id), ['a', 'g']);
      expect(page.categories.single.name('en'), 'Part');
      expect(page.next, 'n');
    });

    test('keeps words as they are, an unknown block as a paragraph', () {
      const words = '  words  as\n they are ';
      final item = parseLibraryItem(
        jsonEncode({
          'schema': 1,
          'item': itemJson(
            'a',
            type: 'article',
            body: [
              {'t': 'h', 'text': words},
              {'t': 'table', 'text': 'x'},
              {'t': 'quote', 'text': 'q', 'source': 's'},
              {'t': 'p'},
              7,
            ],
          )..['sourceUrl'] = 'http://not-safe.org',
        }),
        base,
      );
      expect(item.body.map((b) => b.kind), [
        LibraryBlockKind.heading,
        LibraryBlockKind.paragraph,
        LibraryBlockKind.quote,
      ]);
      expect(item.body.first.text, words);
      expect(item.body.last.source, 's');
      expect(item.sourceUrl, isNull);
    });

    test('a newer schema asks for an update, junk is a server fault', () {
      expect(
        () => parseLibraryPage(pageJson([], schema: 2), base),
        problem(LibraryProblem.tooOld),
      );
      for (final junk in ['', '<html>', '[]', '{}', '{"schema":1}']) {
        expect(
          () => parseLibraryPage(junk, base),
          problem(LibraryProblem.server),
          reason: junk,
        );
      }
    });
  });

  group('over the network', () {
    late HttpServer server;
    late Uri here;
    late HttpLibraryTransport transport;
    final seen = <HttpHeaders>[];

    setUp(() async {
      seen.clear();
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      here = Uri.parse('http://127.0.0.1:${server.port}');
      transport = HttpLibraryTransport(
        here,
        timeout: const Duration(milliseconds: 500),
      );
      server.listen((request) async {
        seen.add(request.headers);
        final response = request.response;
        switch (request.uri.path) {
          case '/ok':
            response.headers.set('etag', '"1"');
            if (request.headers.value('if-none-match') == '"1"') {
              response.statusCode = 304;
            } else {
              response.write('hello');
            }
          case '/moved':
            await response.redirect(here.replace(path: '/ok'));
            return;
          case '/away':
            await response.redirect(Uri.parse('https://elsewhere.org/x'));
            return;
          case '/big':
            response.add(Uint8List(2000));
          case '/slow':
            return;
          case '/broken':
            response.statusCode = 500;
          default:
            response.statusCode = 404;
        }
        await response.close();
      });
    });
    tearDown(() => server.close(force: true));

    Future<LibraryResponse> get(String path, {String? etag}) =>
        transport.get(here.replace(path: path), etag: etag, maxBytes: 1000);

    test('gets, and asks again only for what changed', () async {
      final first = await get('/ok');
      expect(utf8.decode(first.body!), 'hello');
      expect(first.etag, '"1"');
      final again = await get('/ok', etag: first.etag);
      expect(again.body, isNull);
    });

    test('says nothing about the phone', () async {
      await get('/ok');
      expect(seen.single.value('user-agent'), 'Adhkari-library/1');
      expect(seen.single.value('cookie'), isNull);
      expect(seen.single.value('accept-language'), isNull);
    });

    test('follows a redirect on its own server only', () async {
      expect((await get('/moved')).body, isNotNull);
      await expectLater(get('/away'), problem(LibraryProblem.server));
      await expectLater(
        transport.get(Uri.parse('https://elsewhere.org'), maxBytes: 10),
        problem(LibraryProblem.server),
      );
    });

    test('tells the faults apart', () async {
      await expectLater(get('/none'), problem(LibraryProblem.notFound));
      await expectLater(get('/broken'), problem(LibraryProblem.server));
      await expectLater(get('/big'), problem(LibraryProblem.server));
      await expectLater(get('/slow'), problem(LibraryProblem.offline));
      await server.close(force: true);
      await expectLater(get('/ok'), problem(LibraryProblem.offline));
    });
  });

  group('on the phone', () {
    late Directory folder;
    setUp(() => folder = Directory.systemTemp.createTempSync('cache'));
    tearDown(() {
      if (folder.existsSync()) folder.deleteSync(recursive: true);
    });

    Uint8List bytes(int length) => Uint8List(length);

    test('keeps answers for the next run, the oldest used go first', () {
      final cache = LibraryCache(folder, maxBytes: 100);
      cache.write('a', bytes(40), etag: 'ta');
      cache.write('b', bytes(40));
      cache.read('a');
      cache.write('c', bytes(40));
      expect(cache.read('b'), isNull);
      expect(cache.size, 80);
      cache.write('huge', bytes(101));
      expect(cache.read('huge'), isNull);

      final next = LibraryCache(folder, maxBytes: 100);
      expect(next.read('a'), hasLength(40));
      expect(next.etag('a'), 'ta');
      expect(next.size, 80);
      next.clear();
      expect(next.size, 0);
      expect(folder.existsSync(), isFalse);
    });

    test('starts over from a damaged index, or does without a folder', () {
      File('${folder.path}/index.json').writeAsStringSync('{{');
      final cache = LibraryCache(folder);
      expect(cache.size, 0);
      cache.write('a', bytes(1));
      expect(cache.read('a'), isNotNull);
      final none = LibraryCache(null)..write('a', bytes(1));
      expect(none.read('a'), isNull);
    });

    test('serves what was seen, and drops what was taken back', () async {
      final transport = FakeLibraryTransport()..publish(dot);
      transport.pages['/v1/library'] = pageJson([itemJson('a')]);
      transport.pages['/v1/items/a'] = jsonEncode({
        'schema': 1,
        'item': itemJson('a'),
      });
      final library = LibraryRepository(base, transport, LibraryCache(folder));

      final page = await library.page(all);
      final image = page.items.single.image!;
      expect(await library.image(image), dot);
      await library.item('a');

      // The same again is a 304 and the kept body.
      expect((await library.page(all)).items.single.id, 'a');

      transport.offline = true;
      expect(library.cachedPage(all)!.items.single.id, 'a');
      expect(library.cachedItem('a'), isNotNull);
      expect(await library.image(image), dot);
      await expectLater(library.page(all), problem(LibraryProblem.offline));

      transport.offline = false;
      transport.pages.remove('/v1/items/a');
      await expectLater(library.item('a'), problem(LibraryProblem.notFound));
      expect(library.cachedItem('a'), isNull);
      await expectLater(library.item('../x'), problem(LibraryProblem.notFound));
    });

    test('a picture that is not what was promised is not kept', () async {
      final transport = FakeLibraryTransport()..publish(dot);
      final library = LibraryRepository(base, transport, LibraryCache(folder));
      final good = parseLibraryPage(
        pageJson([itemJson('a')]),
        base,
      ).items.single.image!;
      final path = good.url.path;
      transport.media[path] = Uint8List.fromList([...dot]..[20] ^= 1);
      await expectLater(library.image(good), problem(LibraryProblem.server));
      transport.media[path] = Uint8List.fromList([1, 2, 3]);
      await expectLater(library.image(good), problem(LibraryProblem.server));
      expect(library.cache.size, 0);
    });
  });
}
