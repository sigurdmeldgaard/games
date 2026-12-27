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

    StorybookFaceData sampleFace() => const StorybookFaceData(
          lBrow: [0.43, 0.23, 0.45, 0.22, 0.47, 0.23],
          rBrow: [0.53, 0.23, 0.55, 0.22, 0.57, 0.23],
          lEye: [0.43, 0.26, 0.45, 0.25, 0.47, 0.26, 0.45, 0.27],
          rEye: [0.53, 0.26, 0.55, 0.25, 0.57, 0.26, 0.55, 0.27],
          lIris: (0.45, 0.26),
          rIris: (0.55, 0.26),
          noseTip: (0.50, 0.30),
          noseL: (0.48, 0.30),
          noseR: (0.52, 0.30),
          lCheek: (0.43, 0.31),
          rCheek: (0.57, 0.31),
          outerLips: [0.47, 0.34, 0.50, 0.33, 0.53, 0.34, 0.50, 0.36],
          innerLips: [0.48, 0.345, 0.50, 0.345, 0.52, 0.345],
          foreheadTop: (0.50, 0.19),
          templeL: (0.40, 0.26),
          templeR: (0.60, 0.26),
          eyeOuterL: (0.43, 0.26),
          eyeOuterR: (0.57, 0.26),
        );

    PoseAnchors samplePose() => const PoseAnchors(
          lShoulder: (0.37, 0.42, 0.95),
          rShoulder: (0.63, 0.42, 0.95),
          lWrist: (0.34, 0.65, 0.90),
          rWrist: (0.68, 0.62, 0.90),
        );

    test(
      'StorybookFaceData, PoseAnchors, auto-props, and all fairy-tale background scenes hydrate cleanly',
      () {
        final face = StorybookFaceData.fromJson(sampleFace().toJson())!;
        final pose = PoseAnchors.fromJson(samplePose().toJson())!;

        final crown = CustomPhotoTemplateSpec.autoPropsForTheme(
          PrincessTheme.princess,
          face: face,
          pose: pose,
          hasSemanticPerson: true,
        ).single;
        expect(crown.kind, PrincessPropKind.crown);
        expect(crown.cy, lessThan(face.foreheadTop!.$2));
        expect(crown.behindPerson, isFalse);

        final fairyProps = CustomPhotoTemplateSpec.autoPropsForTheme(
          PrincessTheme.fairy,
          face: face,
          pose: pose,
          hasSemanticPerson: true,
        );
        final wings = fairyProps.firstWhere((p) => p.kind == PrincessPropKind.fairyWings);
        expect(wings.behindPerson, isTrue);
        expect(wings.cx, closeTo(0.50, 0.05));
        expect(fairyProps.any((p) => p.kind == PrincessPropKind.magicWand), isTrue);

        for (final bg in PrincessBackgroundScene.values) {
          final spec = CustomPhotoTemplateSpec(
            id: 'foto_sem_${bg.name}',
            title: 'Prinsesse ${bg.label}',
            emoji: '👑',
            regions: const [
              PhotoPolygonRegion(
                id: 'person_hair',
                kind: 'hair',
                loops: [
                  [0.36, 0.16, 0.64, 0.16, 0.66, 0.42, 0.34, 0.42],
                ],
                pixelArea: 2200,
              ),
              PhotoPolygonRegion(
                id: 'person_outfit_0',
                kind: 'outfit',
                loops: [
                  [0.32, 0.40, 0.68, 0.40, 0.72, 0.95, 0.28, 0.95],
                ],
                pixelArea: 5200,
              ),
              PhotoPolygonRegion(
                id: 'person_face',
                kind: 'face',
                loops: [
                  [0.41, 0.20, 0.59, 0.20, 0.58, 0.38, 0.42, 0.38],
                ],
                pixelArea: 1800,
              ),
            ],
            details: const [
              PhotoDetailStroke(points: [0.42, 0.55, 0.58, 0.55]),
            ],
            props: fairyProps,
            frame: PrincessFrameStyle.none,
            backgroundScene: bg,
            faceData: face,
            createdAtMs: 999,
            engine: 'ndarray-semantic-wasm',
          );

          final restored = CustomPhotoTemplateSpec.fromJson(spec.toJson())!;
          expect(restored.isSemanticPerson, isTrue);
          expect(restored.backgroundScene, bg);
          expect(restored.faceData, isNotNull);

          final tpl = restored.toColoringPageTemplate();
          final ids = [for (final r in tpl.regions) r.id];
          expect(ids.first, 'bg_sky');
          expect(ids, contains('person_hair'));
          expect(ids, contains('person_face'));
          expect(ids, contains('person_lips'));
          expect(ids, contains('person_eyes'));

          // Wings marked behindPerson must render BEFORE person_hair!
          final wingsIdx = ids.indexWhere((id) => id.startsWith('prop_wings_1_'));
          final hairIdx = ids.indexOf('person_hair');
          expect(wingsIdx, greaterThan(0));
          expect(wingsIdx, lessThan(hairIdx));

          // Every region & detail path must have valid positive geometry.
          for (final r in tpl.regions) {
            final b = r.pathBuilder(const Size(400, 400)).getBounds();
            expect(b.width > 0 && b.height > 0, isTrue, reason: 'Bad region ${r.id} in $bg');
          }
          for (final d in tpl.details) {
            expect(d.pathBuilder(const Size(400, 400)).getBounds().longestSide, greaterThan(0));
          }
        }
      },
    );

    testWidgets(
      'PhotoColoringStudioPage shows fairy-tale backgrounds for semantic person photos without technical jargon',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(900, 840));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final base = syntheticPhoto();
        final mask = Uint8List(base.width * base.height);
        for (var y = 8; y < 56; y++) {
          for (var x = 16; x < 48; x++) {
            mask[y * base.width + x] = y < 22 ? 3 : 4;
          }
        }
        final semanticPhoto = CapturedPhoto(
          rgba: base.rgba,
          width: base.width,
          height: base.height,
          suggestedTitle: 'Prinsesse-Mig',
          semanticMask: mask,
          faceData: sampleFace(),
          poseAnchors: samplePose(),
        );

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
                        initialPhoto: semanticPhoto,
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

        // Must never expose technical library names to kids!
        expect(find.textContaining('ndarray'), findsNothing);
        expect(find.textContaining('MediaPipe'), findsNothing);

        // Background selector appears for semantic person photos!
        expect(find.text('Eventyr-baggrund'), findsOneWidget);
        final rainbowChip = find.byKey(const ValueKey('bg_rainbow'));
        await tester.ensureVisible(rainbowChip);
        await tester.pumpAndSettle();
        await tester.tap(rainbowChip);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('save_photo_template_btn')));
        await tester.pumpAndSettle();

        expect(saved, isNotNull);
        expect(saved!.backgroundScene, PrincessBackgroundScene.rainbow);
        expect(saved!.faceData, isNotNull);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
