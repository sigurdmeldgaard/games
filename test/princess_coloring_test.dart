import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:playbox/core/storage.dart';
import 'package:playbox/games/princess_coloring/coloring_models.dart';
import 'package:playbox/games/princess_coloring/coloring_templates.dart';
import 'package:playbox/games/princess_coloring/custom_photo_template.dart';
import 'package:playbox/games/princess_coloring/photo_studio_sheet.dart';
import 'package:playbox/games/princess_coloring/photo_worker_bridge.dart';
import 'package:playbox/games/princess_coloring/princess_coloring_game.dart';

void main() {
  group('PrincessColoringTemplates, Patterns & Persistence', () {
    test('tonal gradient swatch creates a 3-stop dimensional gradient', () {
      final swatch = GradientSwatch.tonal(const Color(0xFFFF4D94));
      expect(swatch.colors.length, 3);
      expect(swatch.colors.first, isNot(swatch.colors.last));
    });

    test('ColoringPageArtwork serializes and restores fills, patterns, strokes, and stickers', () {
      final art = ColoringPageArtwork();
      for (final pat in FillPattern.values) {
        art.fills['region_${pat.name}'] = RegionFill(
          colors: const [Color(0xFFFFB8DE), Color(0xFFFF4D94), Color(0xFF9B5DE5)],
          pattern: pat,
        );
      }
      art.strokes.add(
        ColoringStroke(
          points: const [Offset(0.2, 0.3), Offset(0.4, 0.5)],
          colors: const [Color(0xFFFF4D94), Color(0xFF9B5DE5)],
          widthFactor: 0.022,
          regionId: 'skirt_main',
        ),
      );
      art.stickers.add(
        const ColoringSticker(
          normalizedPos: Offset(0.5, 0.5),
          emoji: '👑',
          sizeFactor: 0.085,
        ),
      );

      final raw = art.serialize();
      final restored = ColoringPageArtwork.tryRestore(raw);
      expect(restored, isNotNull);
      expect(restored!.fills.length, FillPattern.values.length);
      for (final pat in FillPattern.values) {
        expect(restored.fills['region_${pat.name}']?.pattern, pat);
        expect(restored.fills['region_${pat.name}']?.colors.length, 3);
      }
      expect(restored.strokes.length, 1);
      expect(restored.strokes.first.regionId, 'skirt_main');
      expect(restored.strokes.first.points.length, 2);
      expect(restored.stickers.length, 1);
      expect(restored.stickers.first.emoji, '👑');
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
      'supports gallery switching, all fill patterns, brush, stickers, undo, and storage restore',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(900, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          const MaterialApp(home: PrincessColoringGame()),
        );
        await tester.pumpAndSettle();

        // Open template gallery and pick Eventyr-slot
        await tester.tap(find.text('Tegninger'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Eventyr'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('template_card_eventyr_slot')));
        await tester.pumpAndSettle();
        expect(find.text('🏰 Eventyr-slot'), findsOneWidget);

        // Exercise fill patterns on canvas
        final canvasCenter =
            tester.getCenter(find.byKey(const ValueKey('coloring_canvas')));
        for (final pat in [
          FillPattern.glitter,
          FillPattern.hearts,
          FillPattern.polka,
          FillPattern.stripes,
          FillPattern.stars,
          FillPattern.scales,
          FillPattern.diamonds,
        ]) {
          final finder = find.byKey(ValueKey('pattern_${pat.name}'));
          await tester.ensureVisible(finder);
          await tester.pumpAndSettle();
          await tester.tap(finder);
          await tester.pumpAndSettle();
          await tester.tapAt(canvasCenter);
          await tester.pumpAndSettle();
        }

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

        // Verify saved into PlayBoxStorage!
        final savedJson =
            PlayBoxStorage.instance.getString('prinsesse_page_eventyr_slot');
        expect(savedJson, isNotNull);
        expect(savedJson, isNotEmpty);

        // Unmount and remount — should restore last page (Eventyr-slot) & saved artwork!
        await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
        await tester.pumpAndSettle();
        await tester.pumpWidget(
          const MaterialApp(home: PrincessColoringGame()),
        );
        await tester.pumpAndSettle();
        expect(find.text('🏰 Eventyr-slot'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'supports zoom in/out/reset controls and forgiving hit-assist on tiny gems',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(600, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        // Reset saved last page to 0 (Balkjole-prinsesse)
        PlayBoxStorage.instance.setInt('prinsesse_last_page', 0);
        PlayBoxStorage.instance.setString('prinsesse_page_prinsesse_bal', '');

        await tester.pumpWidget(
          const MaterialApp(home: PrincessColoringGame()),
        );
        await tester.pumpAndSettle();

        // Tap 5px beside tiny crown_gem_l (located at normalized 0.448, 0.162)
        final canvasFinder = find.byKey(const ValueKey('coloring_canvas'));
        final rect = tester.getRect(canvasFinder);
        final nearGem = Offset(
          rect.left + rect.width * 0.448 - 6,
          rect.top + rect.height * 0.162,
        );
        await tester.tapAt(nearGem);
        await tester.pumpAndSettle();

        final saved = PlayBoxStorage.instance.getString(
          'prinsesse_page_prinsesse_bal',
        );
        expect(saved, isNotNull);
        expect(saved, contains('crown_gem_l'));

        // Zoom in twice via + button, fill while zoomed, then reset to 1x
        await tester.tap(find.byKey(const ValueKey('zoom_in_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('zoom_reset_btn')), findsOneWidget);
        expect(find.text('1.5×'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('zoom_in_btn')));
        await tester.pumpAndSettle();
        expect(find.text('2.3×'), findsOneWidget);

        await tester.tapAt(rect.center);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('zoom_reset_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('zoom_reset_btn')), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Custom Photo Coloring & Princessification', () {
    CapturedPhoto syntheticPhoto() {
      const s = 64;
      final rgba = Uint8List(s * s * 4);
      for (var y = 0; y < s; y++) {
        for (var x = 0; x < s; x++) {
          final idx = (y * s + x) * 4;
          final isCenter = (x - 32) * (x - 32) + (y - 32) * (y - 32) < 18 * 18;
          rgba[idx] = isCenter ? 245 : 140;
          rgba[idx + 1] = isCenter ? 200 : 190;
          rgba[idx + 2] = isCenter ? 175 : 240;
          rgba[idx + 3] = 255;
        }
      }
      return CapturedPhoto(
        rgba: rgba,
        width: s,
        height: s,
        suggestedTitle: 'Test-Prinsesse',
      );
    }

    test('CustomPhotoTemplateSpec serializes, restores, and hydrates all props & frames', () {
      for (final frame in PrincessFrameStyle.values) {
        final spec = CustomPhotoTemplateSpec(
          id: 'foto_test_${frame.name}',
          title: 'Prinsesse ${frame.label}',
          emoji: '👑',
          regions: const [
            PhotoPolygonRegion(
              id: 'photo_r_0',
              points: [0.1, 0.1, 0.9, 0.1, 0.9, 0.9, 0.1, 0.9],
              pixelArea: 4000,
            ),
            PhotoPolygonRegion(
              id: 'photo_r_1',
              points: [0.35, 0.35, 0.65, 0.35, 0.65, 0.65, 0.35, 0.65],
              pixelArea: 1200,
            ),
          ],
          details: const [
            PhotoDetailStroke(points: [0.42, 0.45, 0.48, 0.45]),
          ],
          props: [
            for (var i = 0; i < PrincessPropKind.values.length; i++)
              PrincessProp(
                id: 'prop_$i',
                kind: PrincessPropKind.values[i],
                cx: 0.5,
                cy: 0.25,
                scale: 1.0,
              ),
          ],
          frame: frame,
          createdAtMs: 123456,
        );

        final restored = CustomPhotoTemplateSpec.fromJson(spec.toJson());
        expect(restored, isNotNull);
        expect(restored!.title, spec.title);
        expect(restored.frame, frame);
        expect(restored.props.length, PrincessPropKind.values.length);

        final tpl = restored.toColoringPageTemplate();
        expect(tpl.category, CustomPhotoStore.categoryName);
        expect(tpl.regions.length, greaterThan(15));
        for (final r in tpl.regions) {
          final b = r.pathBuilder(const Size(400, 400)).getBounds();
          expect(b.width > 0 && b.height > 0, isTrue, reason: 'Bad region ${r.id}');
        }
      }
    });

    test('CustomPhotoStore persists and deletes custom templates cleanly', () {
      CustomPhotoStore.saveAll(const []);
      final spec = CustomPhotoTemplateSpec(
        id: 'foto_store_1',
        title: 'Min Kat',
        emoji: '🦄',
        regions: const [
          PhotoPolygonRegion(
            id: 'photo_r_0',
            points: [0.0, 0.0, 1.0, 0.0, 1.0, 1.0, 0.0, 1.0],
            pixelArea: 4096,
          ),
        ],
        details: const [],
        props: CustomPhotoTemplateSpec.defaultPropsForTheme(PrincessTheme.unicorn),
        frame: PrincessFrameStyle.castleArch,
        createdAtMs: 1,
      );

      final afterAdd = CustomPhotoStore.addAndPersist(spec);
      expect(afterAdd.length, 1);
      expect(CustomPhotoStore.loadAll().first.id, 'foto_store_1');

      final afterDelete = CustomPhotoStore.deleteAndPersist('foto_store_1');
      expect(afterDelete, isEmpty);
      expect(CustomPhotoStore.loadAll(), isEmpty);
    });

    test('multi-loop evenOdd photo region punches out inner hole for hit-testing', () {
      final ring = const PhotoPolygonRegion(
        id: 'ring',
        loops: [
          [0.1, 0.1, 0.9, 0.1, 0.9, 0.9, 0.1, 0.9],
          [0.3, 0.3, 0.7, 0.3, 0.7, 0.7, 0.3, 0.7],
        ],
        pixelArea: 1000,
      );
      final spec = CustomPhotoTemplateSpec(
        id: 'foto_hole_test',
        title: 'Ring',
        emoji: '👑',
        regions: [ring],
        details: const [],
        props: const [],
        frame: PrincessFrameStyle.none,
        createdAtMs: 1,
      );
      final tpl = spec.toColoringPageTemplate();
      final ringRegion = tpl.regions.firstWhere((r) => r.id == 'ring');
      final path = ringRegion.pathBuilder(const Size(400, 400));

      // Center of the hole must NOT be inside the ring path!
      expect(path.contains(const Offset(200, 200)), isFalse);
      // Point on the ring band itself MUST be inside the ring path!
      expect(path.contains(const Offset(80, 200)), isTrue);
    });

    testWidgets(
      'PhotoColoringStudioPage traces photo, switches princess themes/props, and saves spec',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(900, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        CustomPhotoTemplateSpec? saved;
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  saved = await Navigator.of(context)
                      .push<CustomPhotoTemplateSpec>(
                    MaterialPageRoute(
                      builder: (_) => PhotoColoringStudioPage(
                        initialPhoto: syntheticPhoto(),
                      ),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('photo_preview_canvas')), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Switch through themes and add a magic wand prop
        await tester.tap(find.byKey(const ValueKey('theme_fairy')));
        await tester.pumpAndSettle();
        final wandFinder = find.byKey(const ValueKey('add_prop_magicWand'));
        await tester.ensureVisible(wandFinder);
        await tester.pumpAndSettle();
        await tester.tap(wandFinder);
        await tester.pumpAndSettle();

        // Drag selected prop on the preview canvas
        final previewCenter =
            tester.getCenter(find.byKey(const ValueKey('photo_preview_canvas')));
        await tester.dragFrom(previewCenter, const Offset(20, -15));
        await tester.pumpAndSettle();

        // Save template
        await tester.tap(find.byKey(const ValueKey('save_photo_template_btn')));
        await tester.pumpAndSettle();

        expect(saved, isNotNull);
        expect(saved!.regions, isNotEmpty);
        expect(saved!.props.any((p) => p.kind == PrincessPropKind.magicWand), isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
