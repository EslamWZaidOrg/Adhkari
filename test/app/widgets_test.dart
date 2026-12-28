import 'package:adhkari/app/theme.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app.dart';

const _long = 'A rather long title that has to wrap on a small phone';

/// Every component once, as a screen would use it.
class _Gallery extends StatelessWidget {
  const _Gallery({required this.controller, required this.onTap});

  final TextEditingController controller;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsetsDirectional.all(AppSpacing.screenMargin),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppSearchField(
              controller: controller,
              hint: _long,
              clearTooltip: 'clear',
            ),
            AppEntrance(
              child: AppCard(
                variant: AppCardVariant.hero,
                onTap: onTap,
                child: const Text('hero card'),
              ),
            ),
            const AppCard(child: Text('plain card')),
            const AppCard(
              variant: AppCardVariant.outlined,
              child: Text('outlined card'),
            ),
            SectionHeader(
              _long,
              trailing: TextButton(onPressed: onTap, child: const Text('more')),
            ),
            const SectionHeader('section'),
            const Align(child: IconTile(Icons.star_outline, selected: true)),
            ListGroup(
              children: [
                NavRow(
                  icon: Icons.settings_outlined,
                  title: _long,
                  subtitle: _long,
                  onTap: onTap,
                ),
                NavRow(
                  icon: Icons.info_outline,
                  title: 'row with a value',
                  trailing: const Text('a long value'),
                  onTap: onTap,
                ),
                const NavRow(title: 'only a title'),
              ],
            ),
            const SizedBox(height: 120, child: GeometricPattern()),
            const GeometricPattern(child: Text('over a pattern')),
            const GoldDivider(),
            const Align(child: StarMedallion(child: Text('12:34'))),
            const Align(
              child: ProgressRing(value: 0.4, child: Text('100 / 100')),
            ),
            for (var i = 1; i < 9; i++)
              AppEntrance(index: i, child: Text('item $i')),
          ],
        ),
      ),
    );
  }
}

Future<void> _pump(
  WidgetTester tester, {
  Brightness brightness = Brightness.dark,
  TextDirection direction = TextDirection.rtl,
  bool reducedMotion = false,
  Widget? child,
  VoidCallback? onTap,
}) async {
  final controller = TextEditingController();
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(brightness),
      builder: (context, app) => Directionality(
        textDirection: direction,
        child: MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(disableAnimations: reducedMotion),
          child: app!,
        ),
      ),
      home: child ?? _Gallery(controller: controller, onTap: onTap ?? () {}),
    ),
  );
}

double _opacity(WidgetTester tester, String text) => tester
    .widget<FadeTransition>(
      find
          .ancestor(of: find.text(text), matching: find.byType(FadeTransition))
          .first,
    )
    .opacity
    .value;

void main() {
  for (final brightness in Brightness.values) {
    for (final direction in TextDirection.values) {
      testWidgets(
        'no overflow at 200% text, ${brightness.name}, ${direction.name}',
        (tester) async {
          useSmallScreen(tester, textScale: 2);
          await _pump(tester, brightness: brightness, direction: direction);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.drag(
            find.byType(SingleChildScrollView).first,
            const Offset(0, -3000),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('labels, targets and contrast, ${brightness.name}', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(600, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final semantics = tester.ensureSemantics();
      await _pump(tester, brightness: brightness);
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      semantics.dispose();
    });
  }

  testWidgets('tappable cards and rows are buttons, headers are headers', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var taps = 0;
    await _pump(tester, onTap: () => taps++);
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.text('hero card')),
      isSemantics(isButton: true, hasTapAction: true, label: 'hero card'),
    );
    expect(
      tester.getSemantics(find.text('section')),
      isSemantics(isHeader: true),
    );
    expect(
      tester.getSemantics(find.text('plain card')),
      isSemantics(isButton: false),
    );
    await tester.tap(find.text('hero card'));
    await tester.ensureVisible(find.text('row with a value'));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.text('row with a value')),
      isSemantics(isButton: true, hasTapAction: true),
    );
    await tester.tap(find.text('row with a value'));
    expect(taps, 2);
    semantics.dispose();
  });

  testWidgets('the search field offers to clear what was typed', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final changes = <String>[];
    await _pump(
      tester,
      child: Scaffold(
        body: AppSearchField(
          controller: controller,
          hint: 'search',
          clearTooltip: 'clear',
          onChanged: changes.add,
        ),
      ),
    );
    expect(find.byTooltip('clear'), findsNothing);
    await tester.enterText(find.byType(TextField), 'abc');
    await tester.pump();
    await tester.tap(find.byTooltip('clear'));
    await tester.pump();
    expect(controller.text, isEmpty);
    expect(changes, ['abc', '']);
    expect(find.byTooltip('clear'), findsNothing);
  });

  testWidgets('the entrance plays once and ends', (tester) async {
    var label = 'first';
    late StateSetter rebuild;
    await _pump(
      tester,
      child: StatefulBuilder(
        builder: (context, setState) {
          rebuild = setState;
          return AppEntrance(index: 2, child: Text(label));
        },
      ),
    );
    expect(_opacity(tester, 'first'), 0);
    await tester.pumpAndSettle();
    expect(_opacity(tester, 'first'), 1);
    rebuild(() => label = 'second');
    await tester.pump();
    expect(_opacity(tester, 'second'), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('late items appear at once', (tester) async {
    await _pump(
      tester,
      child: const AppEntrance(index: 6, child: Text('late')),
    );
    expect(_opacity(tester, 'late'), 1);
  });

  testWidgets('nothing moves with reduced motion', (tester) async {
    await _pump(tester, reducedMotion: true);
    await tester.pump();
    expect(_opacity(tester, 'hero card'), 1);
    expect(_opacity(tester, 'item 3'), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('the progress ring animates to a new value and stops', (
    tester,
  ) async {
    Future<void> show(double value) => _pump(
      tester,
      child: Center(child: ProgressRing(value: value)),
    );
    await show(0);
    await show(1);
    await tester.pump(AppMotion.fast);
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
  });
}
