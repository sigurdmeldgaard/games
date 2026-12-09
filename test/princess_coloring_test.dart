import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:playbox/games/princess_coloring/coloring_models.dart';
import 'package:playbox/games/princess_coloring/coloring_templates.dart';
import 'package:playbox/games/princess_coloring/princess_coloring_game.dart';

void main() {
  group('PrincessColoringTemplates & Gradients', () {
    test('tonal gradient swatch creates a 3-stop dimensional gradient', () {
      final swatch = GradientSwatch.tonal(const Color(0xFFFF4D94));
      expect(swatch.colors.length, 3);
      expect(swatch.colors.first, isNot(swatch.colors.last));
    });

    test('provides 12 distinct fancy templates with valid non-empty vector regions', () {
      final all = PrincessColoringTemplates.all;
      expect(all.length, 12);

      final ids = <String>{};
      for (final tpl in all) {
        expect(ids.add(tpl.id), isTrue, reason: 'Duplicate template ${tpl.id}');
        expect(tpl.title, isNotEmpty);
        expect(tpl.regions.length, greaterThanOrEqualTo(18));

        final regionIds = <String>{};
        for (final region in tpl.regions) {
          expect(
            regionIds.add(region.id),
            isTrue,
            reason: 'Duplicate region ${region.id} in ${tpl.id}',
          );
          final path = region.pathBuilder(const Size(400, 400));
          final bounds = path.getBounds();
          expect(
            bounds.width > 0 && bounds.height > 0,
            isTrue,
            reason: 'Degenerate region ${region.id} in ${tpl.id}',
          );
        }

        for (final detail in tpl.details) {
          final path = detail.pathBuilder(const Size(400, 400));
          expect(path.getBounds().longestSide, greaterThan(0));
        }
      }
    });
  });

  group('PrincessColoringGame Widget', () {
    testWidgets('renders cleanly across phone, tablet, and landscape viewports', (
      tester,
    ) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));

      for (final size in const [
        Size(390, 844),
        Size(900, 900),
        Size(1024, 650),
      ]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(
          const MaterialApp(home: PrincessColoringGame()),
        );
        await tester.pumpAndSettle();
        expect(find.text('Prinsesse-malebog'), findsOneWidget);
        expect(
          tester.takeException(),
          isNull,
          reason: 'Overflow/error at ${size.width}x${size.height}',
        );
      }
    });

    testWidgets(
      'supports gallery switching, tap-to-fill, glitter fill, brush, stickers, and undo',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          const MaterialApp(home: PrincessColoringGame()),
        );
        await tester.pumpAndSettle();

        // Open template gallery and filter to Eventyr
        await tester.tap(find.text('Tegninger'));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('template_card_prinsesse_bal')), findsOneWidget);
        expect(find.byKey(const ValueKey('template_card_enhjoerning')), findsOneWidget);

        await tester.tap(find.text('Eventyr'));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('template_card_eventyr_slot')), findsOneWidget);

        // Pick Eventyr-slot template
        await tester.tap(find.byKey(const ValueKey('template_card_eventyr_slot')));
        await tester.pumpAndSettle();
        expect(find.text('🏰 Eventyr-slot'), findsOneWidget);

        // Tap-to-fill on canvas
        final canvasCenter =
            tester.getCenter(find.byKey(const ValueKey('coloring_canvas')));
        await tester.tapAt(canvasCenter);
        await tester.pumpAndSettle();

        // Switch to Glimmer fill and tap
        await tester.tap(find.text('Glimmer'));
        await tester.pumpAndSettle();
        await tester.tapAt(canvasCenter + const Offset(0, -80));
        await tester.pumpAndSettle();

        // Switch to Pensel and drag inside canvas
        await tester.tap(find.text('Pensel'));
        await tester.pumpAndSettle();
        final g = await tester.startGesture(canvasCenter);
        await g.moveTo(canvasCenter + const Offset(40, 20));
        await g.up();
        await tester.pumpAndSettle();

        // Switch to Stempler and tap
        await tester.tap(find.text('Stempler'));
        await tester.pumpAndSettle();
        await tester.tapAt(canvasCenter + const Offset(-40, -40));
        await tester.pumpAndSettle();

        // Undo works cleanly
        await tester.tap(find.byTooltip('Fortryd'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      },
    );
  });
}
