import 'dart:convert';

import 'package:adhkari/features/stats/popular_card.dart';
import 'package:adhkari/features/stats/usage_counts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';

Future<TestApp> _home(WidgetTester tester, Map<String, Object> board) async {
  tester.view.physicalSize = const Size(360, 5000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final app = TestApp();
  await app.db.writeValue(popularKey, jsonEncode({'schema': 1, ...board}));
  await app.pump(tester);
  await tester.pumpAndSettle();
  return app;
}

void main() {
  testWidgets('a pick that was not counted is not called most shared', (
    tester,
  ) async {
    await _home(tester, {
      'items': <Object>[],
      'pinned': [
        {'id': 'hadith-5509'},
      ],
    });
    expect(find.text('اختيارات أذكاري'), findsOneWidget);
    expect(find.text('الأكتر مشاركة بين الناس'), findsNothing);
  });

  testWidgets('counted and picked are kept apart, none twice', (tester) async {
    await _home(tester, {
      'items': [
        {'id': 'hadith-5509', 'count': 9},
      ],
      'pinned': [
        {'id': 'hadith-5509'},
        {'id': 'hadith-5913'},
        {'id': 'no-such-record'},
      ],
      'title': {'ar': 'أكتر حاجة اتبعتت'},
    });
    expect(find.text('أكتر حاجة اتبعتت'), findsOneWidget);
    expect(find.text('اختيارات أذكاري'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(PopularCard),
        matching: find.byWidgetPredicate(
          (w) => w.runtimeType.toString() == 'NavRow',
        ),
      ),
      findsNWidgets(2),
    );
  });
}
