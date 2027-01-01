import 'dart:io';

import 'package:adhkari/app/widgets/app_sheet.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('every bottom sheet is opened by the shared one', () {
    final others = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            !file.path.endsWith('app_sheet.dart') &&
            file.readAsStringSync().contains('showModalBottomSheet'))
          file.path,
    ];
    expect(others, isEmpty);
  });

  testWidgets('has a button that closes it', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showAppSheet<void>(
                context: context,
                builder: (_) => const Text('inside'),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    final handle = tester.ensureSemantics();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await tester.tap(find.byType(IconButton));
    await tester.pumpAndSettle();
    expect(find.text('inside'), findsNothing);
    handle.dispose();
  });
}
