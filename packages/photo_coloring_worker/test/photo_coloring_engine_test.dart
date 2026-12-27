import 'dart:math' as math;
import 'dart:typed_data';

import 'package:photo_coloring_worker/photo_coloring_engine.dart';
import 'package:test/test.dart';

double _hypot(double dx, double dy) => math.sqrt(dx * dx + dy * dy);

Uint8List _syntheticPortraitRgba(int w, int h) {
  final rgba = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    final ny = y / h;
    for (var x = 0; x < w; x++) {
      final nx = x / w;
      // Soft sky-blue background with gentle camera-like noise
      var r = 170;
      var g = 215;
      var b = 248;

      // Ground strip
      if (ny > 0.78) {
        r = 120;
        g = 195;
        b = 115;
      }

      // Dress triangle
      if (ny > 0.52 && (nx - 0.5).abs() < (ny - 0.44) * 0.65) {
        r = 235;
        g = 75;
        b = 155;
      }

      // Hair silhouette behind head
      final hd = _hypot((nx - 0.5) / 0.20, (ny - 0.36) / 0.22);
      if (hd < 1.0) {
        r = 110;
        g = 68;
        b = 35;
      }

      // Face oval
      final fd = _hypot((nx - 0.5) / 0.14, (ny - 0.36) / 0.16);
      if (fd < 1.0) {
        r = 245;
        g = 210;
        b = 180;
      }

      // Dark eyes & smile inside face (should yield interior detail lines)
      final leftEye = _hypot(nx - 0.45, ny - 0.34);
      final rightEye = _hypot(nx - 0.55, ny - 0.34);
      final smileR = _hypot(nx - 0.5, ny - 0.38);
      final isSmile = ny > 0.40 && (smileR - 0.055).abs() < 0.008 && (nx - 0.5).abs() < 0.05;
      if (leftEye < 0.014 || rightEye < 0.014 || isSmile) {
        r = 35;
        g = 30;
        b = 45;
      }

      // Subtle deterministic sensor noise
      final noise = ((x * 37 + y * 17) % 9) - 4;
      final idx = (y * w + x) * 4;
      rgba[idx] = (r + noise).clamp(0, 255);
      rgba[idx + 1] = (g + noise).clamp(0, 255);
      rgba[idx + 2] = (b + noise).clamp(0, 255);
      rgba[idx + 3] = 255;
    }
  }
  return rgba;
}

void main() {
  const engine = NdarrayPhotoColoringEngine();

  test('converts synthetic portrait into clean closed vector regions and detail lines', () {
    const size = 128;
    final rgba = _syntheticPortraitRgba(size, size);

    final result = engine.processRgba(
      rgba,
      size,
      size,
      detail: 0.45,
      includeInnerLines: true,
    );

    expect(result.engine, 'ndarray-wasm');
    expect(result.regions.length, greaterThanOrEqualTo(4));
    expect(result.regions.length, lessThanOrEqualTo(40));

    // Regions must be sorted largest-to-smallest with valid normalized coordinates.
    for (var i = 0; i < result.regions.length; i++) {
      final reg = result.regions[i];
      expect(reg.points.length, greaterThanOrEqualTo(6));
      expect(reg.points.length.isEven, isTrue);
      for (final coord in reg.points) {
        expect(coord, inInclusiveRange(0.0, 1.0));
      }
      if (i > 0) {
        expect(reg.pixelArea, lessThanOrEqualTo(result.regions[i - 1].pixelArea));
      }
    }

    // Detail lines should be extracted with normalized points.
    expect(result.details, isNotEmpty);
    for (final line in result.details) {
      expect(line.points.length, greaterThanOrEqualTo(4));
      for (final coord in line.points) {
        expect(coord, inInclusiveRange(0.0, 1.0));
      }
    }
  });

  test('detail parameter scales region granularity cleanly', () {
    const size = 128;
    final rgba = _syntheticPortraitRgba(size, size);

    final simple = engine.processRgba(rgba, size, size, detail: 0.0);
    final detailed = engine.processRgba(rgba, size, size, detail: 1.0);

    expect(simple.regions.length, greaterThanOrEqualTo(3));
    expect(detailed.regions.length, greaterThanOrEqualTo(simple.regions.length));
    expect(detailed.regions.length, lessThanOrEqualTo(54));
  });

  test('preserves inner holes on enclosing ring regions so centers are never erased', () {
    const size = 128;
    final rgba = Uint8List(size * size * 4);
    for (var y = 0; y < size; y++) {
      final ny = y / size;
      for (var x = 0; x < size; x++) {
        final nx = x / size;
        final d = _hypot(nx - 0.5, ny - 0.5);
        // Bright outer background, dark mid ring, bright inner circle.
        int r, g, b;
        if (d < 0.18) {
          r = 245; g = 210; b = 180; // Center circle (face)
        } else if (d < 0.34) {
          r = 45; g = 35; b = 60; // Enclosing ring (hair/frame)
        } else {
          r = 225; g = 238; b = 250; // Outer background
        }
        final idx = (y * size + x) * 4;
        rgba[idx] = r;
        rgba[idx + 1] = g;
        rgba[idx + 2] = b;
        rgba[idx + 3] = 255;
      }
    }

    final result = engine.processRgba(rgba, size, size, detail: 0.45);
    // At least one enclosing region (background or mid ring) must carry >= 2 loops
    // (outer contour + inner hole contour).
    final hasHoleLoop = result.regions.any((r) => r.loops.length >= 2);
    expect(hasHoleLoop, isTrue, reason: 'Enclosing ring must preserve inner hole loop');

    // Center circle must exist as its own region with a tight bbox inside [0.25..0.75].
    final hasCenterRegion = result.regions.any((r) {
      var minX = 1.0, maxX = 0.0, minY = 1.0, maxY = 0.0;
      for (var i = 0; i < r.points.length; i += 2) {
        minX = math.min(minX, r.points[i]);
        maxX = math.max(maxX, r.points[i]);
        minY = math.min(minY, r.points[i + 1]);
        maxY = math.max(maxY, r.points[i + 1]);
      }
      return minX > 0.22 && maxX < 0.78 && minY > 0.22 && maxY < 0.78;
    });
    expect(hasCenterRegion, isTrue, reason: 'Center region must be preserved');
  });

  test('does not collapse midtones when bright glare and dark shadow outliers exist', () {
    const size = 128;
    final rgba = Uint8List(size * size * 4);
    for (var y = 0; y < size; y++) {
      final ny = y / size;
      for (var x = 0; x < size; x++) {
        final nx = x / size;
        var r = 175, g = 165, b = 155; // Midtone wall
        if (nx < 0.08 && ny < 0.12) {
          r = 255; g = 255; b = 255; // Bright glare outlier
        } else if (nx > 0.90 && ny > 0.88) {
          r = 4; g = 4; b = 6; // Pure dark outlier
        }
        if (ny > 0.62 && (nx - 0.5).abs() < 0.30) {
          r = 205; g = 115; b = 155; // Pastel shirt
        }
        if (_hypot((nx - 0.5) / 0.20, (ny - 0.38) / 0.22) < 1.0) {
          r = 92; g = 66; b = 44; // Hair
        }
        if (_hypot((nx - 0.5) / 0.14, (ny - 0.40) / 0.16) < 1.0) {
          r = 215; g = 172; b = 148; // Face
        }
        final idx = (y * size + x) * 4;
        rgba[idx] = r;
        rgba[idx + 1] = g;
        rgba[idx + 2] = b;
        rgba[idx + 3] = 255;
      }
    }

    final result = engine.processRgba(rgba, size, size, detail: 0.45);
    expect(result.regions.length, greaterThanOrEqualTo(5));
    // Largest single region must NOT swallow >65% of the portrait.
    expect(result.regions.first.pixelArea, lessThan((size * size * 0.65).round()));
  });

  test('processSemanticPersonRgba separates hair, face, and outfit while excluding background', () {
    const size = 128;
    final rgba = _syntheticPortraitRgba(size, size);
    final mask = Uint8List(size * size);
    for (var y = 0; y < size; y++) {
      final ny = y / size;
      for (var x = 0; x < size; x++) {
        final nx = x / size;
        var cls = 0; // background
        if (ny > 0.52 && (nx - 0.5).abs() < (ny - 0.44) * 0.65) cls = 4; // clothes
        if (_hypot((nx - 0.5) / 0.20, (ny - 0.36) / 0.22) < 1.0) cls = 1; // hair
        if (_hypot((nx - 0.5) / 0.14, (ny - 0.36) / 0.16) < 1.0) cls = 3; // face
        mask[y * size + x] = cls;
      }
    }

    final result = engine.processSemanticPersonRgba(
      rgba,
      mask,
      size,
      size,
      detail: 0.45,
      includeInnerLines: true,
    );

    expect(result.engine, 'ndarray-semantic');
    final kinds = {for (final r in result.regions) r.kind};
    expect(kinds, containsAll(['hair', 'face', 'outfit']));
    // Background was completely removed so no region should cover the entire canvas.
    for (final r in result.regions) {
      expect(r.pixelArea, lessThan(size * size * 0.6));
    }
  });

  test('processSemanticPersonRgba heals face holes/glasses cracks and extracts clean neck', () {
    const size = 144;
    final rgba = _syntheticPortraitRgba(size, size);
    final mask = Uint8List(size * size);
    for (var y = 0; y < size; y++) {
      final ny = y / size;
      for (var x = 0; x < size; x++) {
        final nx = x / size;
        var cls = 0;
        if (ny > 0.56 && (nx - 0.5).abs() < (ny - 0.44) * 0.65) cls = 4; // clothes
        if (_hypot((nx - 0.5) / 0.22, (ny - 0.34) / 0.22) < 1.0) cls = 1; // hair
        // Compact body-skin neck touching chin
        if (ny >= 0.47 && ny <= 0.57 && (nx - 0.5).abs() < 0.055) cls = 2;
        if (_hypot((nx - 0.5) / 0.14, (ny - 0.34) / 0.16) < 1.0) cls = 3; // face

        // Punch realistic eye/mouth holes + a narrow glasses bridge crack inside face!
        if (_hypot(nx - 0.45, ny - 0.32) < 0.024) cls = 0;
        if (_hypot(nx - 0.55, ny - 0.32) < 0.024) cls = 5;
        if ((ny - 0.32).abs() < 0.01 && (nx - 0.5).abs() < 0.13) cls = 5;
        if (_hypot(nx - 0.50, ny - 0.40) < 0.022) cls = 0;

        // Add a stray tiny face noise speckle far in the corner
        if (x >= 4 && x <= 7 && y >= 4 && y <= 7) cls = 3;

        mask[y * size + x] = cls;
      }
    }

    final result = engine.processSemanticPersonRgba(
      rgba,
      mask,
      size,
      size,
      detail: 0.45,
      includeInnerLines: true,
    );

    final face = result.regions.firstWhere((r) => r.kind == 'face');
    // Watertight single connected face: exactly 1 outer loop, zero holes/speckles!
    expect(face.loops.length, 1);

    // Compact neck extracted cleanly and painted BEFORE hair & face!
    final neckIdx = result.regions.indexWhere((r) => r.kind == 'neck');
    final hairIdx = result.regions.indexWhere((r) => r.kind == 'hair');
    final faceIdx = result.regions.indexWhere((r) => r.kind == 'face');
    expect(neckIdx, greaterThanOrEqualTo(0));
    expect(neckIdx, lessThan(hairIdx));
    expect(hairIdx, lessThan(faceIdx));
  });

  test('handles solid-color image gracefully without crashing', () {
    const size = 64;
    final rgba = Uint8List(size * size * 4);
    for (var i = 0; i < rgba.length; i += 4) {
      rgba[i] = 250;
      rgba[i + 1] = 200;
      rgba[i + 2] = 220;
      rgba[i + 3] = 255;
    }

    final result = engine.processRgba(rgba, size, size, detail: 0.5);
    expect(result.regions, isNotEmpty);
    expect(result.regions.first.points.length, greaterThanOrEqualTo(6));
  });
}
