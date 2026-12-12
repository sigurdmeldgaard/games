import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:playbox/core/celebration_prefs.dart';
import 'package:playbox/core/widgets/celebration_stage.dart';
import 'package:playbox/main.dart';

void main() {
  test('CelebrationPrefs cycles through all styles without immediate repeat',
      () {
    final prefs = CelebrationPrefs.instance;
    prefs.setPinnedStyle(null);

    final seen = <CelebrationStyle>{};
    CelebrationStyle? prev;
    for (var i = 0; i < CelebrationStyle.values.length * 2; i++) {
      final next = prefs.nextStyle();
      expect(next, isNot(equals(prev)),
          reason: 'Should not repeat the same style back-to-back');
      seen.add(next);
      prev = next;
    }
    expect(seen.length, CelebrationStyle.values.length);

    prefs.setPinnedStyle(CelebrationStyle.liquidMelt);
    expect(prefs.nextStyle(), CelebrationStyle.liquidMelt);
    expect(prefs.nextStyle(), CelebrationStyle.liquidMelt);
    prefs.setPinnedStyle(null);
  });

  testWidgets('CelebrationStage triggers and completes every style cleanly', (
    tester,
  ) async {
    final stageKey = GlobalKey<CelebrationStageState>();
    await tester.pumpWidget(
      MaterialApp(
        home: CelebrationStage(
          key: stageKey,
          child: const Scaffold(
            backgroundColor: Color(0xFFFFF7EC),
            body: Center(child: Text('Vinder!')),
          ),
        ),
      ),
    );
    await tester.pump();

    for (final style in CelebrationStyle.values) {
      stageKey.currentState!.trigger(style: style);
      // Pump post-frame callback, mid-animation, and completion
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(style.duration);
      await tester.pump(const Duration(milliseconds: 50));
      expect(
        tester.takeException(),
        isNull,
        reason: 'Style ${style.name} threw an exception',
      );
    }
  });

  testWidgets('Home screen opens celebration picker and previews styles', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1024, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const PlayBoxApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Fejringseffekter'));
    await tester.pumpAndSettle();

    expect(find.text('Fejringseffekter'), findsOneWidget);
    for (final style in CelebrationStyle.values) {
      expect(find.text(style.label), findsOneWidget);
    }

    await tester.tap(find.text('Regnbuesmelt'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(CelebrationPrefs.instance.pinnedStyle.value,
        CelebrationStyle.liquidMelt);

    await tester.tap(find.text('Tilfældig mix'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 2500));
    expect(CelebrationPrefs.instance.pinnedStyle.value, isNull);
    expect(tester.takeException(), isNull);
  });
}
