import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:ndarray/ndarray.dart' as np;

/// Compact vector region extracted from a photo in normalized `[0..1, 0..1]`
/// coordinates, ready to hydrate directly into `ColoringRegion`.
///
/// Each region can contain multiple closed loops (outer boundary + any inner
/// holes), rendered with `PathFillType.evenOdd` so an enclosing region NEVER
/// paints over or hides regions inside it.
class ExtractedRegion {
  const ExtractedRegion({
    required this.id,
    required this.loops,
    required this.pixelArea,
    required this.meanRgb,
    this.kind = 'photo',
  });

  final String id;

  /// One or more closed loops, each a flat `[x0, y0, x1, y1, ...]` list
  /// normalized to `[0..1]`. Loop 0 is the largest outer boundary; subsequent
  /// loops are inner holes punched out via `evenOdd`.
  final List<List<double>> loops;
  final int pixelArea;
  final List<int> meanRgb;

  /// Semantic role: `'photo'`, `'hair'`, `'face'`, or `'outfit'`.
  final String kind;

  /// Outer loop shorthand (loop 0).
  List<double> get points => loops.isNotEmpty ? loops.first : const [];

  Map<String, Object> toJson() => {
        'id': id,
        'kind': kind,
        'loops': loops,
        'area': pixelArea,
        'rgb': meanRgb,
      };
}

/// Decorative interior edge line (eyes, eyebrows, smile, fingers, clothes
/// details, patterns) extracted from directional NMS Sobel + XDoG edges.
class ExtractedDetailLine {
  const ExtractedDetailLine({
    required this.points,
    this.strokeWidth = 1.65,
  });

  /// Flat `[x0, y0, x1, y1, ...]` normalized to `[0..1]`.
  final List<double> points;
  final double strokeWidth;

  Map<String, Object> toJson() => {
        'pts': points,
        'w': strokeWidth,
      };
}

/// Full output of the `ndarray` photo-to-coloring-template pipeline.
class PhotoVectorTemplate {
  const PhotoVectorTemplate({
    required this.width,
    required this.height,
    required this.regions,
    required this.details,
    required this.engine,
  });

  final int width;
  final int height;
  final List<ExtractedRegion> regions;
  final List<ExtractedDetailLine> details;
  final String engine;

  Map<String, Object> toJson() => {
        'v': 2,
        'engine': engine,
        'w': width,
        'h': height,
        'regions': [for (final r in regions) r.toJson()],
        'details': [for (final d in details) d.toJson()],
      };
}

/// Converts a raw RGBA image into recognizable, clean coloring-book vector
/// regions and crisp ink detail lines using `package:ndarray`.
///
/// Pipeline:
/// 1. Gentle auto-contrast stretching (2nd..98th percentile luminance).
/// 2. Sharp edge-preserving **guided filter** via `ndarray.pad` + separable
///    `ndarray.convolve2d` + Highway SIMD ufuncs (flattens camera grain without
///    melting faces, fingers, or clothing edges).
/// 3. **Gaussian XDoG + Multi-channel RGB Sobel** `(gx, gy, mag)` via
///    `ndarray.convolve2d` for crisp, faithful ink lines.
/// 4. **Quantile-seeded opponent-color K-means** via `ndarray.argsort`,
///    `ndarray.cdist`, and `ndarray.argmin`.
/// 5. **Boundary-edge-weighted hierarchical merging**: merges adjacent color
///    bands that have weak Sobel gradient along their shared seam (eliminating
///    abstract topographic waves across smooth walls/floors/skin!) while
///    preserving true object boundaries (hair, face, arms, clothes, apron).
/// 6. Exact crack-edge contour tracing with all inner holes (`evenOdd`) +
///    faithful RDP simplification.
/// 7. **Canny-style directional Non-Maximum Suppression + hysteresis** edge
///    tracing from the `ndarray` Sobel + XDoG field for recognizable eyes,
///    nose, lips, hands, laces, and patterns!
class NdarrayPhotoColoringEngine {
  const NdarrayPhotoColoringEngine();

  PhotoVectorTemplate processRgba(
    Uint8List rgba,
    int width,
    int height, {
    double detail = 0.45,
    bool includeInnerLines = true,
  }) {
    if (width < 8 || height < 8) {
      throw ArgumentError('Image too small: ${width}x$height');
    }
    if (rgba.length < width * height * 4) {
      throw ArgumentError(
        'RGBA buffer too short: got ${rgba.length}, need ${width * height * 4}',
      );
    }

    final d = detail.clamp(0.0, 1.0);
    final n = width * height;

    final stage = np.NDArray.scope(() {
      final rRaw = Float32List(n);
      final gRaw = Float32List(n);
      final bRaw = Float32List(n);

      // Gentle 2nd..98th percentile auto-contrast so dim indoor photos pop.
      final hist = Int32List(256);
      for (var i = 0; i < n; i++) {
        final o = i * 4;
        final l = ((rgba[o] * 77 + rgba[o + 1] * 150 + rgba[o + 2] * 29) >> 8)
            .clamp(0, 255);
        hist[l]++;
      }
      var loBin = 0;
      var hiBin = 255;
      final loCut = (n * 0.02).round();
      final hiCut = (n * 0.98).round();
      var acc = 0;
      for (var b = 0; b < 256; b++) {
        acc += hist[b];
        if (acc >= loCut) {
          loBin = b;
          break;
        }
      }
      acc = 0;
      for (var b = 0; b < 256; b++) {
        acc += hist[b];
        if (acc >= hiCut) {
          hiBin = b;
          break;
        }
      }
      final lo = loBin / 255.0;
      final span = math.max(0.24, (hiBin - loBin) / 255.0);
      final invSpan = 1.0 / span;
      const inv255 = 1.0 / 255.0;

      for (var i = 0; i < n; i++) {
        final o = i * 4;
        rRaw[i] = ((rgba[o] * inv255 - lo) * invSpan).clamp(0.0, 1.0);
        gRaw[i] = ((rgba[o + 1] * inv255 - lo) * invSpan).clamp(0.0, 1.0);
        bRaw[i] = ((rgba[o + 2] * inv255 - lo) * invSpan).clamp(0.0, 1.0);
      }

      final shape2d = [height, width];
      final rArr = np.NDArray<np.Float32>.fromTypedData(
        rRaw,
        shape2d,
        np.DType.float32,
      );
      final gArr = np.NDArray<np.Float32>.fromTypedData(
        gRaw,
        shape2d,
        np.DType.float32,
      );
      final bArr = np.NDArray<np.Float32>.fromTypedData(
        bRaw,
        shape2d,
        np.DType.float32,
      );

      final lum0 = np.add(
        np.add(rArr * 0.299, gArr * 0.587),
        bArr * 0.114,
      );

      // Sharp edge-preserving guided filter (small radius so faces & clothing
      // stay crisp instead of melting into abstract blobs!).
      final rSmooth1 = _guidedFilter(lum0, rArr, 3, 0.016 - d * 0.008);
      final gSmooth1 = _guidedFilter(lum0, gArr, 3, 0.016 - d * 0.008);
      final bSmooth1 = _guidedFilter(lum0, bArr, 3, 0.016 - d * 0.008);

      final lumSmooth = np.add(
        np.add(rSmooth1 * 0.299, gSmooth1 * 0.587),
        bSmooth1 * 0.114,
      );

      // Second gentle pass only for flat region segmentation (keeps edges sharp).
      final rFlat = _guidedFilter(lumSmooth, rSmooth1, 2, 0.012 - d * 0.005);
      final gFlat = _guidedFilter(lumSmooth, gSmooth1, 2, 0.012 - d * 0.005);
      final bFlat = _guidedFilter(lumSmooth, bSmooth1, 2, 0.012 - d * 0.005);

      // Multi-channel RGB Sobel gradients via ndarray.convolve2d (captures both
      // luminance AND pure color boundaries like red apron vs dark floor).
      final gxR = _convolveSame3x3(rSmooth1, _sobelX);
      final gyR = _convolveSame3x3(rSmooth1, _sobelY);
      final gxG = _convolveSame3x3(gSmooth1, _sobelX);
      final gyG = _convolveSame3x3(gSmooth1, _sobelY);
      final gxB = _convolveSame3x3(bSmooth1, _sobelX);
      final gyB = _convolveSame3x3(bSmooth1, _sobelY);

      final magR = _mag(gxR, gyR);
      final magG = _mag(gxG, gyG);
      final magB = _mag(gxB, gyB);
      final colorSobel = np.maximum(magR, np.maximum(magG, magB));

      // Luminance Sobel direction on lightly Gaussian-smoothed original luminance
      // for crisp directional Non-Maximum Suppression (NMS) line art!
      final gFine = _gaussianSeparable(lum0, _gauss3);
      final gCoarse = _gaussianSeparable(_gaussianSeparable(lum0, _gauss5), _gauss5);
      final gxLum = _convolveSame3x3(gFine, _sobelX);
      final gyLum = _convolveSame3x3(gFine, _sobelY);
      final lumSobel = _mag(gxLum, gyLum);

      // XDoG dark-feature boost: positive where pixels are darker than local
      // neighborhood (eyes, eyebrows, nostrils, lips, laces, belt buckle, tulips).
      final zeroArr = np.NDArray.zeros(const [1, 1], np.DType.float32);
      final darkDog = np.maximum(np.subtract(gCoarse * 0.992, gFine), zeroArr);

      // Combined crisp ink strength for line-art tracing (extra weight on dark
      // local features so both eyes, eyebrows, nostrils, and lips pop cleanly!).
      final inkStrength = np.add(
        np.maximum(colorSobel, lumSobel) * 0.80,
        darkDog * 3.8,
      );

      final sobelData = colorSobel.toTypedData();
      final inkData = inkStrength.toTypedData();
      final gxData = gxLum.toTypedData();
      final gyData = gyLum.toTypedData();

      final rOut = rFlat.toTypedData();
      final gOut = gFlat.toTypedData();
      final bOut = bFlat.toTypedData();

      // Build chroma-rich opponent-color feature matrix [N, 3] so shaded skin
      // (lit cheek vs shaded chin) stays ONE unified face region instead of
      // splitting along soft lighting gradients, while clothes/hair/apron pop!
      final features = Float32List(n * 3);
      final lumVals = Float32List(n);
      for (var i = 0; i < n; i++) {
        final r = rOut[i].clamp(0.0, 1.0);
        final g = gOut[i].clamp(0.0, 1.0);
        final b = bOut[i].clamp(0.0, 1.0);
        final l = 0.299 * r + 0.587 * g + 0.114 * b;
        lumVals[i] = l;
        features[i * 3] = l * 0.90;
        features[i * 3 + 1] = (r - g) * 1.70;
        features[i * 3 + 2] = ((r + g) * 0.5 - b) * 1.45;
      }

      final k = (6 + (d * 4).round()).clamp(6, 10);
      final labels = _kmeansQuantizeBalanced(features, lumVals, n, k);

      return (
        labels: labels,
        rOut: rOut,
        gOut: gOut,
        bOut: bOut,
        sobelData: sobelData,
        inkData: inkData,
        gxData: gxData,
        gyData: gyData,
      );
    });

    // Edge-guided splitting on strong silhouette edges + gentle 1-pass cleanup
    // (avoiding heavy majority smoothing that melts corners & features).
    final edgeSplit = _applyEdgeWalls(
      stage.labels,
      stage.sobelData,
      width,
      height,
      detail: d,
    );
    var labels = _majoritySmooth(edgeSplit, width, height, passes: 1);

    // Boundary-edge-weighted hierarchical merging:
    // Smooth lighting gradients on walls/floors have weak Sobel gradient along
    // their seam -> automatically merged! Strong object boundaries stay crisp!
    final minArea = (n * (0.0055 - d * 0.0038)).round().clamp(32, 480);
    final maxRegions = (20 + (d * 40).round()).clamp(20, 60);
    final merged = _segmentAndMergeByEdge(
      labels,
      stage.rOut,
      stage.gOut,
      stage.bOut,
      stage.sobelData,
      width,
      height,
      minArea: minArea,
      maxRegions: maxRegions,
      detail: d,
    );

    // Re-extract clean contiguous components.
    final finalSeg = _extractComponents(
      merged.compGrid,
      stage.rOut,
      stage.gOut,
      stage.bOut,
      width,
      height,
    );

    finalSeg.components.sort((a, b) => b.area.compareTo(a.area));

    // Faithful RDP simplification (tight tolerance so silhouettes stay true to
    // the photo instead of turning into abstract wiggly curves!).
    final scaleNorm = width / 224.0;
    final rdpEps = (1.10 - d * 0.35) * scaleNorm;
    final extractedRegions = <ExtractedRegion>[];
    var regionNum = 0;

    for (final comp in finalSeg.components) {
      if (comp.area < 16) continue;
      final rawLoops = _traceAllLoops(
        finalSeg.grid,
        width,
        height,
        comp.id,
      );
      if (rawLoops.isEmpty) continue;

      final encodedLoops = <List<double>>[];
      for (var li = 0; li < rawLoops.length; li++) {
        final loop = rawLoops[li];
        if (li > 0 && loop.absArea < 12.0) continue;

        final simplified = _rdpClosed(loop.pts, rdpEps, width, height);
        if (simplified.length < 3) continue;

        final flat = <double>[];
        for (final p in simplified) {
          flat.add(_round4((p.$1 / width).clamp(0.0, 1.0)));
          flat.add(_round4((p.$2 / height).clamp(0.0, 1.0)));
        }
        if (flat.length >= 6) {
          encodedLoops.add(flat);
        }
      }

      if (encodedLoops.isNotEmpty) {
        extractedRegions.add(
          ExtractedRegion(
            id: 'photo_r_${regionNum++}',
            loops: encodedLoops,
            pixelArea: comp.area,
            meanRgb: [
              (comp.meanR * 255).round().clamp(0, 255),
              (comp.meanG * 255).round().clamp(0, 255),
              (comp.meanB * 255).round().clamp(0, 255),
            ],
          ),
        );
      }
    }

    if (extractedRegions.isEmpty) {
      extractedRegions.add(
        ExtractedRegion(
          id: 'photo_r_0',
          loops: const [
            [0.0, 0.0, 1.0, 0.0, 1.0, 1.0, 0.0, 1.0],
          ],
          pixelArea: n,
          meanRgb: const [255, 255, 255],
        ),
      );
    }

    // Crisp Canny-NMS + hysteresis ink strokes (eyes, nose, lips, hands, laces,
    // belt buckle, flower motifs) — this is what makes portraits unmistakable!
    final details = <ExtractedDetailLine>[];
    if (includeInnerLines) {
      details.addAll(
        _extractCrispInkLines(
          stage.inkData,
          stage.gxData,
          stage.gyData,
          finalSeg.grid,
          width,
          height,
          detail: d,
        ),
      );
    }

    return PhotoVectorTemplate(
      width: width,
      height: height,
      regions: extractedRegions,
      details: details,
      engine: 'ndarray-wasm',
    );
  }

  /// Semantic person coloring-book mode: uses a MediaPipe 6-class mask
  /// (`0=bg, 1=hair, 2=body-skin, 3=face-skin, 4=clothes, 5=accessories`) to
  /// completely drop the background, keep hair and face as clean closed regions,
  /// subdivide clothes+hands cleanly using `package:ndarray` chroma k-means +
  /// boundary-edge-weighted merging, and trace crisp Canny-NMS Bézier outfit
  /// detail lines strictly inside the outfit (zero face/background clutter!).
  PhotoVectorTemplate processSemanticPersonRgba(
    Uint8List rgba,
    Uint8List semanticMask,
    int width,
    int height, {
    double detail = 0.45,
    bool includeInnerLines = true,
  }) {
    final n = width * height;
    if (width < 16 || height < 16 || rgba.length < n * 4 || semanticMask.length < n) {
      return processRgba(
        rgba,
        width,
        height,
        detail: detail,
        includeInnerLines: includeInnerLines,
      );
    }

    final d = detail.clamp(0.0, 1.0);

    // Map 6-class MediaPipe categories into 4 clean semantic buckets:
    // 0 = background, 1 = hair, 2 = face, 3 = body+clothes+hands+accessories
    // Also remember raw body-skin (class 2) so we can isolate a clean,
    // connected neck region directly under the chin when present!
    final rawSem = Int32List(n);
    final rawBodySkin = Uint8List(n);
    var fgCount = 0;
    for (var i = 0; i < n; i++) {
      final m = semanticMask[i];
      if (m == 0) {
        rawSem[i] = 0;
      } else if (m == 1) {
        rawSem[i] = 1;
        fgCount++;
      } else if (m == 3) {
        rawSem[i] = 2;
        fgCount++;
      } else {
        rawSem[i] = 3;
        if (m == 2) rawBodySkin[i] = 1;
        fgCount++;
      }
    }

    // If person mask is unexpectedly tiny, fall back to general photo mode.
    if (fgCount < n * 0.03) {
      return processRgba(
        rgba,
        width,
        height,
        detail: detail,
        includeInnerLines: includeInnerLines,
      );
    }

    final cleanSem = _majoritySmooth(rawSem, width, height, passes: 2);

    // ---- 0. Enforce watertight connectedness for face, hair, and neck ----
    // 0a. Face (class 2): morphological closing bridges narrow glasses/wisp/
    //     shadow cracks, interior hole-fill guarantees zero punched-out eyes/
    //     mouth/shadow holes, and tiny stray face speckles are absorbed!
    _enforceConnectedFace(cleanSem, width, height);

    // 0b. Hair (class 1): morphological closing (never overwriting face),
    //     small interior hole fill, and tiny stray speckle removal.
    _enforceConnectedHair(cleanSem, width, height);

    // 0c. Neck (class 4, optional): cleanly isolate compact body-skin touching
    //     the chin so the neck is one crisp fillable piece instead of getting
    //     shredded by outfit k-means around collars or necklaces.
    final hasNeck = _extractCleanNeck(cleanSem, rawBodySkin, width, height);

    return np.NDArray.scope(() {
      final rRaw = Float32List(n);
      final gRaw = Float32List(n);
      final bRaw = Float32List(n);
      const inv255 = 1.0 / 255.0;
      for (var i = 0; i < n; i++) {
        final o = i * 4;
        rRaw[i] = rgba[o] * inv255;
        gRaw[i] = rgba[o + 1] * inv255;
        bRaw[i] = rgba[o + 2] * inv255;
      }

      final shape2d = [height, width];
      final rArr = np.NDArray<np.Float32>.fromTypedData(rRaw, shape2d, np.DType.float32);
      final gArr = np.NDArray<np.Float32>.fromTypedData(gRaw, shape2d, np.DType.float32);
      final bArr = np.NDArray<np.Float32>.fromTypedData(bRaw, shape2d, np.DType.float32);
      final lum0 = np.add(np.add(rArr * 0.299, gArr * 0.587), bArr * 0.114);

      final rS = _guidedFilter(lum0, rArr, 4, 0.011 - d * 0.004);
      final gS = _guidedFilter(lum0, gArr, 4, 0.011 - d * 0.004);
      final bS = _guidedFilter(lum0, bArr, 4, 0.011 - d * 0.004);
      final lumS = np.add(np.add(rS * 0.299, gS * 0.587), bS * 0.114);

      final rG = _gaussianSeparable(rS, _gauss3);
      final gG = _gaussianSeparable(gS, _gauss3);
      final bG = _gaussianSeparable(bS, _gauss3);

      final gxR = _convolveSame3x3(rG, _sobelX);
      final gyR = _convolveSame3x3(rG, _sobelY);
      final gxG = _convolveSame3x3(gG, _sobelX);
      final gyG = _convolveSame3x3(gG, _sobelY);
      final gxB = _convolveSame3x3(bG, _sobelX);
      final gyB = _convolveSame3x3(bG, _sobelY);

      final magR = _mag(gxR, gyR).toTypedData();
      final magG = _mag(gxG, gyG).toTypedData();
      final magB = _mag(gxB, gyB).toTypedData();
      final gxRd = gxR.toTypedData();
      final gyRd = gyR.toTypedData();
      final gxGd = gxG.toTypedData();
      final gyGd = gyG.toTypedData();
      final gxBd = gxB.toTypedData();
      final gyBd = gyB.toTypedData();

      final gFine = _gaussianSeparable(lumS, _gauss3);
      final gCoarse = _gaussianSeparable(_gaussianSeparable(lumS, _gauss5), _gauss5);
      final zeroArr = np.NDArray.zeros(const [1, 1], np.DType.float32);
      final fineDog = np.maximum(np.subtract(gCoarse, gFine), zeroArr).toTypedData();

      final rData = rS.toTypedData();
      final gData = gS.toTypedData();
      final bData = bS.toTypedData();

      // Dominant RGB Sobel magnitude & direction
      final sobelData = Float32List(n);
      final domGx = Float32List(n);
      final domGy = Float32List(n);
      for (var i = 0; i < n; i++) {
        if (magR[i] >= magG[i] && magR[i] >= magB[i]) {
          sobelData[i] = magR[i];
          domGx[i] = gxRd[i];
          domGy[i] = gyRd[i];
        } else if (magG[i] >= magB[i]) {
          sobelData[i] = magG[i];
          domGx[i] = gxGd[i];
          domGy[i] = gyGd[i];
        } else {
          sobelData[i] = magB[i];
          domGx[i] = gxBd[i];
          domGy[i] = gyBd[i];
        }
      }

      // ---- 1. Subdivide ONLY body+clothes (cleanSem == 3) via ndarray k-means ----
      final bodyIdx = <int>[];
      for (var i = 0; i < n; i++) {
        if (cleanSem[i] == 3) bodyIdx.add(i);
      }
      final nb = bodyIdx.length;

      final partGrid = Int32List(n)..fillRange(0, n, -1);
      final outfitRegions = <ExtractedRegion>[];

      if (nb >= 80) {
        final bodyFeat = Float32List(nb * 3);
        final bodyLum = Float32List(nb);
        for (var j = 0; j < nb; j++) {
          final i = bodyIdx[j];
          final r = rData[i].clamp(0.0, 1.0);
          final g = gData[i].clamp(0.0, 1.0);
          final b = bData[i].clamp(0.0, 1.0);
          final l = 0.299 * r + 0.587 * g + 0.114 * b;
          bodyLum[j] = l;
          bodyFeat[j * 3] = l * 0.90;
          bodyFeat[j * 3 + 1] = (r - g) * 1.95;
          bodyFeat[j * 3 + 2] = ((r + g) * 0.5 - b) * 1.65;
        }

        final k = (4 + (d * 3).round()).clamp(4, 7);
        final bodyLabels = _kmeansQuantizeBalanced(bodyFeat, bodyLum, nb, k);
        for (var j = 0; j < nb; j++) {
          partGrid[bodyIdx[j]] = bodyLabels[j];
        }

        // Smooth outfit sub-labels strictly inside cleanSem == 3
        var smoothOutfit = Int32List.fromList(partGrid);
        final counts = <int, int>{};
        for (var pass = 0; pass < 3; pass++) {
          final nxt = Int32List.fromList(smoothOutfit);
          for (var y = 1; y < height - 1; y++) {
            final row = y * width;
            for (var x = 1; x < width - 1; x++) {
              final idx = row + x;
              if (cleanSem[idx] != 3) continue;
              counts.clear();
              var best = smoothOutfit[idx];
              var bestC = 0;
              for (var dy = -1; dy <= 1; dy++) {
                final nRow = (y + dy) * width;
                for (var dx = -1; dx <= 1; dx++) {
                  final nbIdx = nRow + x + dx;
                  if (cleanSem[nbIdx] != 3) continue;
                  final v = smoothOutfit[nbIdx];
                  final c = (counts[v] ?? 0) + 1;
                  counts[v] = c;
                  if (c > bestC) {
                    bestC = c;
                    best = v;
                  }
                }
              }
              if (bestC >= 5) nxt[idx] = best;
            }
          }
          smoothOutfit = nxt;
        }

        // Extract connected components strictly inside outfit & merge weak-edge
        // shadow folds + small speckles so clothes (cardigan, corset, belt, apron)
        // are clean, chunky fillable shapes!
        final compGrid = Int32List(n)..fillRange(0, n, -1);
        final queue = Int32List(n);
        final compArea = <int>[];
        final compR = <double>[];
        final compG = <double>[];
        final compB = <double>[];
        var nextComp = 0;

        for (var start = 0; start < n; start++) {
          if (cleanSem[start] != 3 || compGrid[start] != -1) continue;
          final target = smoothOutfit[start];
          final id = nextComp++;
          compGrid[start] = id;
          var qh = 0;
          var qt = 0;
          queue[qt++] = start;
          var count = 0;
          var sr = 0.0;
          var sg = 0.0;
          var sb = 0.0;
          while (qh < qt) {
            final idx = queue[qh++];
            count++;
            sr += rData[idx];
            sg += gData[idx];
            sb += bData[idx];
            final x = idx % width;
            final y = idx ~/ width;
            if (x > 0 && cleanSem[idx - 1] == 3 && compGrid[idx - 1] == -1 && smoothOutfit[idx - 1] == target) {
              compGrid[idx - 1] = id;
              queue[qt++] = idx - 1;
            }
            if (x + 1 < width && cleanSem[idx + 1] == 3 && compGrid[idx + 1] == -1 && smoothOutfit[idx + 1] == target) {
              compGrid[idx + 1] = id;
              queue[qt++] = idx + 1;
            }
            if (y > 0 && cleanSem[idx - width] == 3 && compGrid[idx - width] == -1 && smoothOutfit[idx - width] == target) {
              compGrid[idx - width] = id;
              queue[qt++] = idx - width;
            }
            if (y + 1 < height && cleanSem[idx + width] == 3 && compGrid[idx + width] == -1 && smoothOutfit[idx + width] == target) {
              compGrid[idx + width] = id;
              queue[qt++] = idx + width;
            }
          }
          compArea.add(count);
          compR.add(sr);
          compG.add(sg);
          compB.add(sb);
        }

        if (nextComp > 0) {
          final parent = Int32List.fromList(List<int>.generate(nextComp, (i) => i));
          final active = List<bool>.filled(nextComp, true);
          final adjLen = List<Map<int, int>>.generate(nextComp, (_) => {});
          final adjEdge = List<Map<int, double>>.generate(nextComp, (_) => {});

          int find(int x) {
            var r = x;
            while (parent[r] != r) {
              r = parent[r];
            }
            var c = x;
            while (parent[c] != r) {
              final nxt = parent[c];
              parent[c] = r;
              c = nxt;
            }
            return r;
          }

          for (var y = 0; y < height; y++) {
            final row = y * width;
            for (var x = 0; x < width; x++) {
              final idx = row + x;
              final a = compGrid[idx];
              if (a < 0) continue;
              if (x + 1 < width) {
                final b = compGrid[idx + 1];
                if (b >= 0 && a != b) {
                  final e = math.max(sobelData[idx], sobelData[idx + 1]);
                  adjLen[a][b] = (adjLen[a][b] ?? 0) + 1;
                  adjLen[b][a] = (adjLen[b][a] ?? 0) + 1;
                  adjEdge[a][b] = (adjEdge[a][b] ?? 0.0) + e;
                  adjEdge[b][a] = (adjEdge[b][a] ?? 0.0) + e;
                }
              }
              if (y + 1 < height) {
                final b = compGrid[idx + width];
                if (b >= 0 && a != b) {
                  final e = math.max(sobelData[idx], sobelData[idx + width]);
                  adjLen[a][b] = (adjLen[a][b] ?? 0) + 1;
                  adjLen[b][a] = (adjLen[b][a] ?? 0) + 1;
                  adjEdge[a][b] = (adjEdge[a][b] ?? 0.0) + e;
                  adjEdge[b][a] = (adjEdge[b][a] ?? 0.0) + e;
                }
              }
            }
          }

          var activeCount = nextComp;

          void mergeInto(int small, int target) {
            small = find(small);
            target = find(target);
            if (small == target) return;
            parent[small] = target;
            active[small] = false;
            activeCount--;
            compArea[target] += compArea[small];
            compR[target] += compR[small];
            compG[target] += compG[small];
            compB[target] += compB[small];
            adjLen[target].remove(small);
            adjEdge[target].remove(small);
            for (final entry in adjLen[small].entries) {
              final nb = find(entry.key);
              if (nb == target || !active[nb]) continue;
              final len = entry.value;
              final eSum = adjEdge[small][entry.key] ?? 0.0;
              adjLen[target][nb] = (adjLen[target][nb] ?? 0) + len;
              adjEdge[target][nb] = (adjEdge[target][nb] ?? 0.0) + eSum;
              adjLen[nb].remove(small);
              adjEdge[nb].remove(small);
              adjLen[nb][target] = (adjLen[nb][target] ?? 0) + len;
              adjEdge[nb][target] = (adjEdge[nb][target] ?? 0.0) + eSum;
            }
            adjLen[small].clear();
            adjEdge[small].clear();
          }

          double cDist(int a, int b) {
            final dr = compR[a] / compArea[a] - compR[b] / compArea[b];
            final dg = compG[a] / compArea[a] - compG[b] / compArea[b];
            final db = compB[a] / compArea[a] - compB[b] / compArea[b];
            return math.sqrt(dr * dr + dg * dg + db * db);
          }

          double bEdge(int a, int b) {
            final len = adjLen[a][b] ?? 1;
            return (adjEdge[a][b] ?? 0.0) / math.max(1, len);
          }

          // Pass 1: Merge tiny outfit speckles (< minOutfitArea) into best neighbor
          final minOutfitArea = (nb * (0.011 - d * 0.007)).round().clamp(90, 480);
          final order = List<int>.generate(nextComp, (i) => i)
            ..sort((a, b) => compArea[a].compareTo(compArea[b]));
          for (final rawId in order) {
            if (activeCount <= 3) break;
            final id = find(rawId);
            if (!active[id] || compArea[id] >= minOutfitArea) continue;
            int? best;
            var bestCost = double.infinity;
            for (final e in adjLen[id].entries) {
              final nb = find(e.key);
              if (nb == id || !active[nb]) continue;
              final cost = (bEdge(id, nb) * 1.3 + cDist(id, nb) + 0.03) /
                  (1.0 + 0.06 * math.sqrt(e.value));
              if (cost < bestCost) {
                bestCost = cost;
                best = nb;
              }
            }
            if (best != null) mergeInto(id, best);
          }

          // Pass 2: Merge soft shadow folds inside same-colored fabric (e.g., red apron fold!)
          final weakThresh = 0.30 - d * 0.10;
          var mergedAny = true;
          while (mergedAny && activeCount > 4) {
            mergedAny = false;
            var pA = -1;
            var pB = -1;
            var bestRatio = 1.0;
            for (var i = 0; i < nextComp; i++) {
              if (!active[i]) continue;
              for (final e in adjLen[i].entries) {
                final nb = find(e.key);
                if (nb <= i || !active[nb]) continue;
                final cd = cDist(i, nb);
                final be = bEdge(i, nb);
                final limit = cd < 0.22 ? weakThresh * 1.30 : weakThresh;
                if (be < limit && cd < 0.32) {
                  final ratio = be / limit;
                  if (ratio < bestRatio) {
                    bestRatio = ratio;
                    pA = i;
                    pB = nb;
                  }
                }
              }
            }
            if (pA != -1 && pB != -1) {
              if (compArea[pA] < compArea[pB]) {
                mergeInto(pA, pB);
              } else {
                mergeInto(pB, pA);
              }
              mergedAny = true;
            }
          }

          // Pass 3: Cap outfit parts cleanly (10..24)
          final maxOutfitParts = (10 + (d * 14).round()).clamp(10, 24);
          while (activeCount > maxOutfitParts) {
            var pick = -1;
            var pickNb = -1;
            var bestScore = double.infinity;
            for (var i = 0; i < nextComp; i++) {
              if (!active[i]) continue;
              for (final e in adjLen[i].entries) {
                final nb = find(e.key);
                if (nb == i || !active[nb]) continue;
                final score = math.sqrt(compArea[i]) * (bEdge(i, nb) * 1.3 + cDist(i, nb) + 0.04);
                if (score < bestScore) {
                  bestScore = score;
                  pick = i;
                  pickNb = nb;
                }
              }
            }
            if (pick == -1 || pickNb == -1) break;
            mergeInto(pick, pickNb);
          }

          for (var i = 0; i < n; i++) {
            if (compGrid[i] >= 0) compGrid[i] = find(compGrid[i]);
          }

          // Tuck outfit edges 2px underneath adjacent neck/hair/face pixels so
          // Bézier curve smoothing never leaves white collar/shoulder slivers!
          final tuckedOutfit = _tuckGridUnder(
            compGrid,
            cleanSem,
            width,
            height,
            const {1, 2, 4},
            radius: 2,
          );

          final roots = <int>{};
          for (var i = 0; i < n; i++) {
            if (compGrid[i] >= 0) roots.add(compGrid[i]);
          }
          final sortedRoots = roots.toList()
            ..sort((a, b) => compArea[b].compareTo(compArea[a]));

          final rdpEps = (1.40 - d * 0.35) * (width / 360.0);
          var oNum = 0;
          for (final root in sortedRoots) {
            if (compArea[root] < 80) continue;
            final rawLoops = _traceAllLoops(tuckedOutfit, width, height, root);
            final encoded = <List<double>>[];
            for (var li = 0; li < rawLoops.length; li++) {
              if (li > 0 && rawLoops[li].absArea < 40.0) continue;
              final simp = _rdpClosed(rawLoops[li].pts, rdpEps, width, height);
              if (simp.length < 3) continue;
              encoded.add([
                for (final p in simp) ...[
                  _round4((p.$1 / width).clamp(0.0, 1.0)),
                  _round4((p.$2 / height).clamp(0.0, 1.0)),
                ],
              ]);
            }
            if (encoded.isNotEmpty) {
              final area = compArea[root];
              outfitRegions.add(
                ExtractedRegion(
                  id: 'person_outfit_${oNum++}',
                  kind: 'outfit',
                  loops: encoded,
                  pixelArea: area,
                  meanRgb: [
                    (compR[root] / area * 255).round().clamp(0, 255),
                    (compG[root] / area * 255).round().clamp(0, 255),
                    (compB[root] / area * 255).round().clamp(0, 255),
                  ],
                ),
              );
            }
          }
        }
      }

      // ---- 2. Assemble semantic regions: Outfit -> Neck -> Hair -> Face ----
      // Painting outfit first, then neck, then hair (draping over shoulders!),
      // then solid watertight face on top — with 2px tuck-under overlap —
      // guarantees ZERO white slivers at hairline, chin, neck, or shoulders!
      final regions = <ExtractedRegion>[];
      final semRdp = 1.25 * (width / 360.0);

      List<List<double>> traceMask(
        Int32List maskGrid,
        int targetVal, {
        required double minHoleArea,
      }) {
        final rawLoops = _traceAllLoops(maskGrid, width, height, targetVal);
        final out = <List<double>>[];
        for (var li = 0; li < rawLoops.length; li++) {
          if (li > 0 && rawLoops[li].absArea < minHoleArea) continue;
          final simp = _rdpClosed(rawLoops[li].pts, semRdp, width, height);
          if (simp.length < 3) continue;
          out.add([
            for (final p in simp) ...[
              _round4((p.$1 / width).clamp(0.0, 1.0)),
              _round4((p.$2 / height).clamp(0.0, 1.0)),
            ],
          ]);
        }
        return out;
      }

      regions.addAll(outfitRegions);

      if (hasNeck) {
        final tuckedNeck = _tuckBinaryUnder(
          cleanSem,
          4,
          width,
          height,
          const {1, 2},
          radius: 2,
        );
        final neckLoops = traceMask(tuckedNeck, 1, minHoleArea: 1e9);
        if (neckLoops.isNotEmpty) {
          regions.add(
            ExtractedRegion(
              id: 'person_neck',
              kind: 'neck',
              loops: neckLoops,
              pixelArea: _countVal(cleanSem, 4),
              meanRgb: const [240, 204, 178],
            ),
          );
        }
      }

      final tuckedHair = _tuckBinaryUnder(
        cleanSem,
        1,
        width,
        height,
        const {2},
        radius: 2,
      );
      final hairLoops = traceMask(tuckedHair, 1, minHoleArea: 64.0);
      if (hairLoops.isNotEmpty) {
        regions.add(
          ExtractedRegion(
            id: 'person_hair',
            kind: 'hair',
            loops: hairLoops,
            pixelArea: _countVal(cleanSem, 1),
            meanRgb: const [230, 195, 110],
          ),
        );
      }

      // Face is already watertight (zero interior holes), so all returned
      // loops are clean solid outer boundaries!
      final faceLoops = traceMask(cleanSem, 2, minHoleArea: 36.0);
      if (faceLoops.isNotEmpty) {
        regions.add(
          ExtractedRegion(
            id: 'person_face',
            kind: 'face',
            loops: faceLoops,
            pixelArea: _countVal(cleanSem, 2),
            meanRgb: const [245, 210, 185],
          ),
        );
      }

      // ---- 3. Crisp ndarray Canny-NMS Bézier details STRICTLY inside clothes ----
      final details = <ExtractedDetailLine>[];
      if (includeInnerLines && nb >= 80) {
        final outfitInk = Float32List(n);
        var sum = 0.0;
        var sumSq = 0.0;
        for (final idx in bodyIdx) {
          final v = sobelData[idx] + math.max(0.0, fineDog[idx] - 0.015) * 3.8;
          outfitInk[idx] = v;
          sum += v;
          sumSq += v * v;
        }
        final mean = sum / nb;
        final std = math.sqrt(math.max(0.0, sumSq / nb - mean * mean));
        final hi = math.max(0.24, mean + std * (0.95 - d * 0.35));
        final loT = hi * 0.42;

        final nms = Float32List(n);
        for (var y = 2; y < height - 2; y++) {
          final row = y * width;
          for (var x = 2; x < width - 2; x++) {
            final idx = row + x;
            final v = outfitInk[idx];
            if (v < loT) continue;
            final ax = domGx[idx].abs();
            final ay = domGy[idx].abs();
            double n1;
            double n2;
            if (ax > ay * 2.414) {
              n1 = outfitInk[idx - 1];
              n2 = outfitInk[idx + 1];
            } else if (ay > ax * 2.414) {
              n1 = outfitInk[idx - width];
              n2 = outfitInk[idx + width];
            } else if ((domGx[idx] >= 0) == (domGy[idx] >= 0)) {
              n1 = outfitInk[idx - width - 1];
              n2 = outfitInk[idx + width + 1];
            } else {
              n1 = outfitInk[idx - width + 1];
              n2 = outfitInk[idx + width - 1];
            }
            if (v >= n1 && v >= n2) nms[idx] = v;
          }
        }

        final edge = Uint8List(n);
        final queue = Int32List(n);
        var qh = 0;
        var qt = 0;
        for (final idx in bodyIdx) {
          if (nms[idx] >= hi) {
            edge[idx] = 1;
            queue[qt++] = idx;
          }
        }
        const dirs = [
          (1, 0),
          (1, 1),
          (0, 1),
          (-1, 1),
          (-1, 0),
          (-1, -1),
          (0, -1),
          (1, -1),
        ];
        while (qh < qt) {
          final idx = queue[qh++];
          final cx = idx % width;
          final cy = idx ~/ width;
          for (final (dx, dy) in dirs) {
            final nx = cx + dx;
            final ny = cy + dy;
            if (nx < 2 || nx >= width - 2 || ny < 2 || ny >= height - 2) continue;
            final nbIdx = ny * width + nx;
            if (edge[nbIdx] == 0 && nms[nbIdx] >= loT) {
              edge[nbIdx] = 1;
              queue[qt++] = nbIdx;
            }
          }
        }

        final visited = Uint8List(n);
        final chains = <(double score, List<(double, double)> pts)>[];
        for (var y = 2; y < height - 2; y++) {
          for (var x = 2; x < width - 2; x++) {
            final start = y * width + x;
            if (edge[start] == 0 || visited[start] != 0) continue;
            visited[start] = 1;
            final fwd = <(double, double)>[(x + 0.5, y + 0.5)];
            var score = nms[start];

            void walk(int sx, int sy, List<(double, double)> out) {
              var cx = sx;
              var cy = sy;
              while (out.length < 160) {
                var bestIdx = -1;
                var bestVal = -1.0;
                var bx = cx;
                var by = cy;
                for (final (dx, dy) in dirs) {
                  final nx = cx + dx;
                  final ny = cy + dy;
                  if (nx < 2 || nx >= width - 2 || ny < 2 || ny >= height - 2) continue;
                  final nbIdx = ny * width + nx;
                  if (edge[nbIdx] != 0 && visited[nbIdx] == 0 && nms[nbIdx] > bestVal) {
                    bestVal = nms[nbIdx];
                    bestIdx = nbIdx;
                    bx = nx;
                    by = ny;
                  }
                }
                if (bestIdx == -1) break;
                visited[bestIdx] = 1;
                cx = bx;
                cy = by;
                score += bestVal;
                out.add((cx + 0.5, cy + 0.5));
              }
            }

            walk(x, y, fwd);
            final bwd = <(double, double)>[];
            walk(x, y, bwd);
            final full = [...bwd.reversed, ...fwd];
            if (full.length >= 6) {
              chains.add((score, full));
            }
          }
        }

        chains.sort((a, b) => b.$1.compareTo(a.$1));
        final maxLines = (55 + (d * 75).round()).clamp(55, 130);
        final rdpEps = 1.05 * (width / 360.0);
        for (final (_, rawChain) in chains.take(maxLines)) {
          final simp = _rdpOpen(rawChain, rdpEps, width, height);
          if (simp.length < 2) continue;
          details.add(
            ExtractedDetailLine(
              points: [
                for (final p in simp) ...[
                  _round4((p.$1 / width).clamp(0.0, 1.0)),
                  _round4((p.$2 / height).clamp(0.0, 1.0)),
                ],
              ],
              strokeWidth: 1.65,
            ),
          );
        }
      }

      return PhotoVectorTemplate(
        width: width,
        height: height,
        regions: regions,
        details: details,
        engine: 'ndarray-semantic',
      );
    });
  }

  int _countVal(Int32List list, int target) {
    var c = 0;
    for (var i = 0; i < list.length; i++) {
      if (list[i] == target) c++;
    }
    return c;
  }

  /// Separable square dilation of a binary `[0, 1]` mask by [radius].
  Uint8List _dilateBinary(Uint8List src, int w, int h, int radius) {
    if (radius <= 0) return Uint8List.fromList(src);
    final tmp = Uint8List(w * h);
    for (var y = 0; y < h; y++) {
      final row = y * w;
      var run = 0;
      for (var x = 0; x < math.min(w, radius); x++) {
        if (src[row + x] != 0) run++;
      }
      for (var x = 0; x < w; x++) {
        if (x + radius < w && src[row + x + radius] != 0) run++;
        if (x - radius - 1 >= 0 && src[row + x - radius - 1] != 0) run--;
        if (run > 0) tmp[row + x] = 1;
      }
    }
    final out = Uint8List(w * h);
    for (var x = 0; x < w; x++) {
      var run = 0;
      for (var y = 0; y < math.min(h, radius); y++) {
        if (tmp[y * w + x] != 0) run++;
      }
      for (var y = 0; y < h; y++) {
        if (y + radius < h && tmp[(y + radius) * w + x] != 0) run++;
        if (y - radius - 1 >= 0 && tmp[(y - radius - 1) * w + x] != 0) run--;
        if (run > 0) out[y * w + x] = 1;
      }
    }
    return out;
  }

  /// Separable square erosion of a binary `[0, 1]` mask by [radius].
  Uint8List _erodeBinary(Uint8List src, int w, int h, int radius) {
    if (radius <= 0) return Uint8List.fromList(src);
    final tmp = Uint8List(w * h);
    for (var y = 0; y < h; y++) {
      final row = y * w;
      var zeros = 0;
      for (var x = 0; x < math.min(w, radius); x++) {
        if (src[row + x] == 0) zeros++;
      }
      for (var x = 0; x < w; x++) {
        if (x + radius < w && src[row + x + radius] == 0) zeros++;
        if (x - radius - 1 >= 0 && src[row + x - radius - 1] == 0) zeros--;
        if (zeros == 0) tmp[row + x] = 1;
      }
    }
    final out = Uint8List(w * h);
    for (var x = 0; x < w; x++) {
      var zeros = 0;
      for (var y = 0; y < math.min(h, radius); y++) {
        if (tmp[y * w + x] == 0) zeros++;
      }
      for (var y = 0; y < h; y++) {
        if (y + radius < h && tmp[(y + radius) * w + x] == 0) zeros++;
        if (y - radius - 1 >= 0 && tmp[(y - radius - 1) * w + x] == 0) zeros--;
        if (zeros == 0) out[y * w + x] = 1;
      }
    }
    return out;
  }

  /// Flood-fills from the image border over `mask == 0` and fills any enclosed
  /// interior hole whose area is `<= maxHoleArea` (set `maxHoleArea = n` to
  /// make the shape 100% watertight!).
  void _fillBinaryHoles(Uint8List mask, int w, int h, {required int maxHoleArea}) {
    final n = w * h;
    final visited = Uint8List(n);
    final queue = Int32List(n);
    var qh = 0;
    var qt = 0;

    void tryPushBorder(int idx) {
      if (mask[idx] == 0 && visited[idx] == 0) {
        visited[idx] = 1;
        queue[qt++] = idx;
      }
    }

    for (var x = 0; x < w; x++) {
      tryPushBorder(x);
      tryPushBorder((h - 1) * w + x);
    }
    for (var y = 1; y < h - 1; y++) {
      tryPushBorder(y * w);
      tryPushBorder(y * w + w - 1);
    }

    while (qh < qt) {
      final idx = queue[qh++];
      final x = idx % w;
      final y = idx ~/ w;
      if (x > 0 && mask[idx - 1] == 0 && visited[idx - 1] == 0) {
        visited[idx - 1] = 1;
        queue[qt++] = idx - 1;
      }
      if (x + 1 < w && mask[idx + 1] == 0 && visited[idx + 1] == 0) {
        visited[idx + 1] = 1;
        queue[qt++] = idx + 1;
      }
      if (y > 0 && mask[idx - w] == 0 && visited[idx - w] == 0) {
        visited[idx - w] = 1;
        queue[qt++] = idx - w;
      }
      if (y + 1 < h && mask[idx + w] == 0 && visited[idx + w] == 0) {
        visited[idx + w] = 1;
        queue[qt++] = idx + w;
      }
    }

    if (maxHoleArea >= n) {
      for (var i = 0; i < n; i++) {
        if (mask[i] == 0 && visited[i] == 0) mask[i] = 1;
      }
      return;
    }

    // Selective hole-fill by connected hole component size
    for (var start = 0; start < n; start++) {
      if (mask[start] != 0 || visited[start] != 0) continue;
      qh = 0;
      qt = 0;
      visited[start] = 1;
      queue[qt++] = start;
      while (qh < qt) {
        final idx = queue[qh++];
        final x = idx % w;
        final y = idx ~/ w;
        if (x > 0 && mask[idx - 1] == 0 && visited[idx - 1] == 0) {
          visited[idx - 1] = 1;
          queue[qt++] = idx - 1;
        }
        if (x + 1 < w && mask[idx + 1] == 0 && visited[idx + 1] == 0) {
          visited[idx + 1] = 1;
          queue[qt++] = idx + 1;
        }
        if (y > 0 && mask[idx - w] == 0 && visited[idx - w] == 0) {
          visited[idx - w] = 1;
          queue[qt++] = idx - w;
        }
        if (y + 1 < h && mask[idx + w] == 0 && visited[idx + w] == 0) {
          visited[idx + w] = 1;
          queue[qt++] = idx + w;
        }
      }
      if (qt <= maxHoleArea) {
        for (var k = 0; k < qt; k++) {
          mask[queue[k]] = 1;
        }
      }
    }
  }

  /// Makes face (class 2) cleanly connected and watertight for flood fill:
  /// morphological closing bridges narrow glasses/wisp/shadow gaps, hole-fill
  /// eliminates punched-out eyes/mouth/nostrils, and tiny stray face speckles
  /// are absorbed into their dominant neighbor.
  void _enforceConnectedFace(Int32List sem, int w, int h) {
    final n = w * h;
    final face = Uint8List(n);
    var count = 0;
    for (var i = 0; i < n; i++) {
      if (sem[i] == 2) {
        face[i] = 1;
        count++;
      }
    }
    if (count < 24) return;

    final closeR = (3 * w / 360.0).round().clamp(1, 5);
    final closed = _erodeBinary(_dilateBinary(face, w, h, closeR), w, h, closeR);
    _fillBinaryHoles(closed, w, h, maxHoleArea: n);

    // Connected-component analysis on closed face mask
    final comp = Int32List(n)..fillRange(0, n, -1);
    final queue = Int32List(n);
    final compSizes = <int>[];
    var bestComp = -1;
    var bestSize = 0;
    var nextId = 0;

    for (var start = 0; start < n; start++) {
      if (closed[start] == 0 || comp[start] != -1) continue;
      final id = nextId++;
      var qh = 0;
      var qt = 0;
      comp[start] = id;
      queue[qt++] = start;
      while (qh < qt) {
        final idx = queue[qh++];
        final x = idx % w;
        final y = idx ~/ w;
        if (x > 0 && closed[idx - 1] != 0 && comp[idx - 1] == -1) {
          comp[idx - 1] = id;
          queue[qt++] = idx - 1;
        }
        if (x + 1 < w && closed[idx + 1] != 0 && comp[idx + 1] == -1) {
          comp[idx + 1] = id;
          queue[qt++] = idx + 1;
        }
        if (y > 0 && closed[idx - w] != 0 && comp[idx - w] == -1) {
          comp[idx - w] = id;
          queue[qt++] = idx - w;
        }
        if (y + 1 < h && closed[idx + w] != 0 && comp[idx + w] == -1) {
          comp[idx + w] = id;
          queue[qt++] = idx + w;
        }
      }
      compSizes.add(qt);
      if (qt > bestSize) {
        bestSize = qt;
        bestComp = id;
      }
    }

    if (bestComp == -1) return;
    final minKeep = math.max(40, (bestSize * 0.10).round());

    for (var i = 0; i < n; i++) {
      final c = comp[i];
      if (c != -1 && (c == bestComp || compSizes[c] >= minKeep)) {
        sem[i] = 2;
      } else if (sem[i] == 2) {
        // Reassign discarded stray face speckle to dominant neighbor
        sem[i] = _dominantOtherNeighbor(sem, w, h, i, exclude: 2);
      }
    }
  }

  /// Cleans hair (class 1) connectedness without overwriting face (class 2).
  void _enforceConnectedHair(Int32List sem, int w, int h) {
    final n = w * h;
    final hair = Uint8List(n);
    var count = 0;
    for (var i = 0; i < n; i++) {
      if (sem[i] == 1) {
        hair[i] = 1;
        count++;
      }
    }
    if (count < 24) return;

    final closeR = (2 * w / 360.0).round().clamp(1, 3);
    final closed = _erodeBinary(_dilateBinary(hair, w, h, closeR), w, h, closeR);
    _fillBinaryHoles(closed, w, h, maxHoleArea: (n * 0.015).round().clamp(30, 2200));

    // Never overwrite face pixels
    for (var i = 0; i < n; i++) {
      if (sem[i] == 2) closed[i] = 0;
    }

    // Drop tiny disconnected hair noise speckles (< 0.12% of image)
    final comp = Int32List(n)..fillRange(0, n, -1);
    final queue = Int32List(n);
    final minHairArea = (n * 0.0012).round().clamp(24, 180);
    final compSizes = <int>[];
    var nextId = 0;

    for (var start = 0; start < n; start++) {
      if (closed[start] == 0 || comp[start] != -1) continue;
      final id = nextId++;
      var qh = 0;
      var qt = 0;
      comp[start] = id;
      queue[qt++] = start;
      while (qh < qt) {
        final idx = queue[qh++];
        final x = idx % w;
        final y = idx ~/ w;
        if (x > 0 && closed[idx - 1] != 0 && comp[idx - 1] == -1) {
          comp[idx - 1] = id;
          queue[qt++] = idx - 1;
        }
        if (x + 1 < w && closed[idx + 1] != 0 && comp[idx + 1] == -1) {
          comp[idx + 1] = id;
          queue[qt++] = idx + 1;
        }
        if (y > 0 && closed[idx - w] != 0 && comp[idx - w] == -1) {
          comp[idx - w] = id;
          queue[qt++] = idx - w;
        }
        if (y + 1 < h && closed[idx + w] != 0 && comp[idx + w] == -1) {
          comp[idx + w] = id;
          queue[qt++] = idx + w;
        }
      }
      compSizes.add(qt);
    }

    for (var i = 0; i < n; i++) {
      final c = comp[i];
      if (c != -1 && compSizes[c] >= minHairArea) {
        if (sem[i] != 2) sem[i] = 1;
      } else if (sem[i] == 1) {
        sem[i] = _dominantOtherNeighbor(sem, w, h, i, exclude: 1);
      }
    }
  }

  /// Isolates a compact, cleanly connected neck region (class 4) directly below
  /// the chin when MediaPipe's `2=body-skin` neatly identifies the neck without
  /// bleeding into clothing.
  bool _extractCleanNeck(
    Int32List sem,
    Uint8List rawBodySkin,
    int w,
    int h,
  ) {
    final n = w * h;
    var fMinX = w;
    var fMaxX = -1;
    var fMinY = h;
    var fMaxY = -1;
    var faceArea = 0;
    for (var y = 0; y < h; y++) {
      final row = y * w;
      for (var x = 0; x < w; x++) {
        if (sem[row + x] == 2) {
          faceArea++;
          if (x < fMinX) fMinX = x;
          if (x > fMaxX) fMaxX = x;
          if (y < fMinY) fMinY = y;
          if (y > fMaxY) fMaxY = y;
        }
      }
    }
    if (faceArea < 80 || fMaxX <= fMinX || fMaxY <= fMinY) return false;

    final faceW = fMaxX - fMinX + 1;
    final faceH = fMaxY - fMinY + 1;
    final neckTop = fMinY + (faceH * 0.65).round();
    final neckBot = math.min(h - 1, fMaxY + (faceH * 0.52).round());
    final neckMinX = math.max(0, fMinX - (faceW * 0.18).round());
    final neckMaxX = math.min(w - 1, fMaxX + (faceW * 0.18).round());

    final cand = Uint8List(n);
    for (var y = neckTop; y <= neckBot; y++) {
      final row = y * w;
      for (var x = neckMinX; x <= neckMaxX; x++) {
        final idx = row + x;
        if (sem[idx] == 3 && rawBodySkin[idx] != 0) {
          cand[idx] = 1;
        }
      }
    }

    // BFS from candidate pixels directly touching face (sem == 2)
    final neckMask = Uint8List(n);
    final queue = Int32List(n);
    var qh = 0;
    var qt = 0;

    for (var y = neckTop; y <= neckBot; y++) {
      final row = y * w;
      for (var x = neckMinX; x <= neckMaxX; x++) {
        final idx = row + x;
        if (cand[idx] == 0) continue;
        final touchesFace = (y > 0 && sem[idx - w] == 2) ||
            (y + 1 < h && sem[idx + w] == 2) ||
            (x > 0 && sem[idx - 1] == 2) ||
            (x + 1 < w && sem[idx + 1] == 2);
        if (touchesFace && neckMask[idx] == 0) {
          neckMask[idx] = 1;
          queue[qt++] = idx;
        }
      }
    }

    while (qh < qt) {
      final idx = queue[qh++];
      final x = idx % w;
      final y = idx ~/ w;
      if (x > neckMinX && cand[idx - 1] != 0 && neckMask[idx - 1] == 0) {
        neckMask[idx - 1] = 1;
        queue[qt++] = idx - 1;
      }
      if (x < neckMaxX && cand[idx + 1] != 0 && neckMask[idx + 1] == 0) {
        neckMask[idx + 1] = 1;
        queue[qt++] = idx + 1;
      }
      if (y > neckTop && cand[idx - w] != 0 && neckMask[idx - w] == 0) {
        neckMask[idx - w] = 1;
        queue[qt++] = idx - w;
      }
      if (y < neckBot && cand[idx + w] != 0 && neckMask[idx + w] == 0) {
        neckMask[idx + w] = 1;
        queue[qt++] = idx + w;
      }
    }

    final minNeckArea = math.max(48, (faceArea * 0.04).round());
    final maxNeckArea = (faceArea * 0.65).round();
    if (qt < minNeckArea || qt > maxNeckArea) return false;

    final closeR = (2 * w / 360.0).round().clamp(1, 3);
    final closed = _erodeBinary(_dilateBinary(neckMask, w, h, closeR), w, h, closeR);
    _fillBinaryHoles(closed, w, h, maxHoleArea: n);

    var placed = 0;
    for (var i = 0; i < n; i++) {
      if (closed[i] != 0 && sem[i] == 3) {
        sem[i] = 4;
        placed++;
      }
    }
    return placed >= minNeckArea;
  }

  int _dominantOtherNeighbor(
    Int32List sem,
    int w,
    int h,
    int idx, {
    required int exclude,
  }) {
    final x = idx % w;
    final y = idx ~/ w;
    final counts = <int, int>{};
    var best = 0;
    var bestC = 0;
    for (var dy = -2; dy <= 2; dy++) {
      final ny = y + dy;
      if (ny < 0 || ny >= h) continue;
      final row = ny * w;
      for (var dx = -2; dx <= 2; dx++) {
        final nx = x + dx;
        if (nx < 0 || nx >= w) continue;
        final v = sem[row + nx];
        if (v == exclude) continue;
        final c = (counts[v] ?? 0) + 1;
        counts[v] = c;
        if (c > bestC) {
          bestC = c;
          best = v;
        }
      }
    }
    return best;
  }

  /// Expands a single semantic class (`sem == target`) by [radius] pixels ONLY
  /// into pixels belonging to [underClasses] (regions painted ABOVE it) so
  /// Bézier smoothing never opens white hairline/chin/collar seams!
  Int32List _tuckBinaryUnder(
    Int32List sem,
    int target,
    int w,
    int h,
    Set<int> underClasses, {
    required int radius,
  }) {
    final n = w * h;
    final bin = Uint8List(n);
    for (var i = 0; i < n; i++) {
      if (sem[i] == target) bin[i] = 1;
    }
    final dil = _dilateBinary(bin, w, h, radius);
    final out = Int32List(n);
    for (var i = 0; i < n; i++) {
      if (bin[i] != 0 || (dil[i] != 0 && underClasses.contains(sem[i]))) {
        out[i] = 1;
      }
    }
    return out;
  }

  /// Expands multi-label [compGrid] (`>= 0`) by [radius] pixels ONLY into
  /// pixels belonging to [underClasses] in [sem].
  Int32List _tuckGridUnder(
    Int32List compGrid,
    Int32List sem,
    int w,
    int h,
    Set<int> underClasses, {
    required int radius,
  }) {
    var cur = Int32List.fromList(compGrid);
    for (var step = 0; step < radius; step++) {
      final nxt = Int32List.fromList(cur);
      for (var y = 0; y < h; y++) {
        final row = y * w;
        for (var x = 0; x < w; x++) {
          final idx = row + x;
          if (cur[idx] >= 0 || !underClasses.contains(sem[idx])) continue;
          int picked = -1;
          if (y + 1 < h && cur[idx + w] >= 0) {
            picked = cur[idx + w];
          } else if (x > 0 && cur[idx - 1] >= 0) {
            picked = cur[idx - 1];
          } else if (x + 1 < w && cur[idx + 1] >= 0) {
            picked = cur[idx + 1];
          } else if (y > 0 && cur[idx - w] >= 0) {
            picked = cur[idx - w];
          }
          if (picked >= 0) nxt[idx] = picked;
        }
      }
      cur = nxt;
    }
    return cur;
  }

  static final List<double> _sobelX = [
    -1, 0, 1,
    -2, 0, 2,
    -1, 0, 1,
  ];

  static final List<double> _sobelY = [
    -1, -2, -1,
    0, 0, 0,
    1, 2, 1,
  ];

  static final List<double> _gauss3 = [0.25, 0.5, 0.25];
  static final List<double> _gauss5 = [0.0625, 0.25, 0.375, 0.25, 0.0625];

  np.NDArray<np.Float32> _mag(
    np.NDArray<np.Float32> gx,
    np.NDArray<np.Float32> gy,
  ) {
    final sq = np.add(np.multiply(gx, gx), np.multiply(gy, gy));
    return np.sqrt<np.Float32, np.Float32>(sq);
  }

  np.NDArray<np.Float32> _gaussianSeparable(
    np.NDArray<np.Float32> input,
    List<double> k1d,
  ) {
    final r = k1d.length ~/ 2;
    final kVals = Float32List.fromList(k1d);
    final kx = np.NDArray<np.Float32>.fromTypedData(
      kVals,
      [1, k1d.length],
      np.DType.float32,
    );
    final ky = np.NDArray<np.Float32>.fromTypedData(
      kVals,
      [k1d.length, 1],
      np.DType.float32,
    );
    final padded = np.pad(
      input,
      np.PadWidth.all(r),
      mode: np.PadMode.edge,
    );
    final hPass = np.convolve2d(padded, kx, mode: np.ConvMode.valid);
    return np.convolve2d(hPass, ky, mode: np.ConvMode.valid);
  }

  np.NDArray<np.Float32> _convolveSame3x3(
    np.NDArray<np.Float32> input,
    List<double> kernel3x3,
  ) {
    final padded = np.pad(
      input,
      np.PadWidth.all(1),
      mode: np.PadMode.edge,
    );
    final kernel = np.NDArray<np.Float32>.fromTypedData(
      Float32List.fromList(kernel3x3),
      const [3, 3],
      np.DType.float32,
    );
    return np.convolve2d(padded, kernel, mode: np.ConvMode.valid);
  }

  np.NDArray<np.Float32> _boxMean(np.NDArray<np.Float32> input, int radius) {
    final kLen = radius * 2 + 1;
    final weight = 1.0 / kLen;
    final kVals = Float32List(kLen)..fillRange(0, kLen, weight);
    final kx = np.NDArray<np.Float32>.fromTypedData(
      kVals,
      [1, kLen],
      np.DType.float32,
    );
    final ky = np.NDArray<np.Float32>.fromTypedData(
      kVals,
      [kLen, 1],
      np.DType.float32,
    );
    final padded = np.pad(
      input,
      np.PadWidth.all(radius),
      mode: np.PadMode.edge,
    );
    final horiz = np.convolve2d(padded, kx, mode: np.ConvMode.valid);
    return np.convolve2d(horiz, ky, mode: np.ConvMode.valid);
  }

  np.NDArray<np.Float32> _guidedFilter(
    np.NDArray<np.Float32> guide,
    np.NDArray<np.Float32> src,
    int radius,
    double eps,
  ) {
    final meanI = _boxMean(guide, radius);
    final meanP = _boxMean(src, radius);
    final corrI = _boxMean(np.multiply(guide, guide), radius);
    final corrIp = _boxMean(np.multiply(guide, src), radius);

    final varI = np.subtract(corrI, np.multiply(meanI, meanI));
    final covIp = np.subtract(corrIp, np.multiply(meanI, meanP));

    final denom = varI + eps;
    final a = np.divide(covIp, denom);
    final b = np.subtract(meanP, np.multiply(a, meanI));

    final meanA = _boxMean(a, radius);
    final meanB = _boxMean(b, radius);
    return np.add(np.multiply(meanA, guide), meanB);
  }

  /// Quantile-seeded deterministic k-means powered by `ndarray.argsort`,
  /// `ndarray.cdist`, and `ndarray.argmin`.
  Int32List _kmeansQuantizeBalanced(
    Float32List features,
    Float32List lumVals,
    int n,
    int k,
  ) {
    final stride = math.max(1, n ~/ 4096);
    final sampleCount = (n + stride - 1) ~/ stride;
    final sampleBuf = Float32List(sampleCount * 3);
    final sampleLum = Float32List(sampleCount);

    for (var s = 0; s < sampleCount; s++) {
      final px = s * stride;
      final srcIdx = px * 3;
      sampleBuf[s * 3] = features[srcIdx];
      sampleBuf[s * 3 + 1] = features[srcIdx + 1];
      sampleBuf[s * 3 + 2] = features[srcIdx + 2];
      sampleLum[s] = lumVals[px];
    }

    final lumArr = np.NDArray<np.Float32>.fromTypedData(
      sampleLum,
      [sampleCount],
      np.DType.float32,
    );
    final sortedOrder = np.argsort(lumArr).toTypedData();

    final centroidsBuf = Float32List(k * 3);
    for (var c = 0; c < k; c++) {
      final frac = 0.06 + (0.88 * (c + 0.5) / k);
      final centerRank =
          (frac * (sampleCount - 1)).round().clamp(0, sampleCount - 1);
      final halfWin = math.max(2, sampleCount ~/ (k * 8));
      final loR = math.max(0, centerRank - halfWin);
      final hiR = math.min(sampleCount - 1, centerRank + halfWin);
      var s0 = 0.0;
      var s1 = 0.0;
      var s2 = 0.0;
      final cnt = hiR - loR + 1;
      for (var r = loR; r <= hiR; r++) {
        final sIdx = sortedOrder[r];
        s0 += sampleBuf[sIdx * 3];
        s1 += sampleBuf[sIdx * 3 + 1];
        s2 += sampleBuf[sIdx * 3 + 2];
      }
      centroidsBuf[c * 3] = s0 / cnt;
      centroidsBuf[c * 3 + 1] = s1 / cnt;
      centroidsBuf[c * 3 + 2] = s2 / cnt;
    }

    if (k >= 6) {
      var bestWarmIdx = -1;
      var bestWarmVal = 0.14;
      var bestCoolIdx = -1;
      var bestCoolVal = 0.14;
      for (var s = 0; s < sampleCount; s++) {
        final rg = sampleBuf[s * 3 + 1];
        final yb = sampleBuf[s * 3 + 2];
        final warm = rg + yb * 0.5;
        final cool = -yb + (-rg) * 0.4;
        if (warm > bestWarmVal) {
          bestWarmVal = warm;
          bestWarmIdx = s;
        }
        if (cool > bestCoolVal) {
          bestCoolVal = cool;
          bestCoolIdx = s;
        }
      }
      if (bestWarmIdx >= 0) {
        centroidsBuf[(k - 2) * 3] = sampleBuf[bestWarmIdx * 3];
        centroidsBuf[(k - 2) * 3 + 1] = sampleBuf[bestWarmIdx * 3 + 1];
        centroidsBuf[(k - 2) * 3 + 2] = sampleBuf[bestWarmIdx * 3 + 2];
      }
      if (bestCoolIdx >= 0) {
        centroidsBuf[(k - 1) * 3] = sampleBuf[bestCoolIdx * 3];
        centroidsBuf[(k - 1) * 3 + 1] = sampleBuf[bestCoolIdx * 3 + 1];
        centroidsBuf[(k - 1) * 3 + 2] = sampleBuf[bestCoolIdx * 3 + 2];
      }
    }

    final sampleArr = np.NDArray<np.Float32>.fromTypedData(
      sampleBuf,
      [sampleCount, 3],
      np.DType.float32,
    );

    final sum0 = Float64List(k);
    final sum1 = Float64List(k);
    final sum2 = Float64List(k);
    final counts = Int32List(k);

    for (var iter = 0; iter < 10; iter++) {
      final centroidArr = np.NDArray<np.Float32>.fromTypedData(
        centroidsBuf,
        [k, 3],
        np.DType.float32,
      );
      final dists = np.cdist(
        sampleArr,
        centroidArr,
        metric: np.DistanceMetric.euclidean,
      );
      final nearest = np.argmin(dists, axis: 1).toTypedData();

      sum0.fillRange(0, k, 0.0);
      sum1.fillRange(0, k, 0.0);
      sum2.fillRange(0, k, 0.0);
      counts.fillRange(0, k, 0);

      for (var s = 0; s < sampleCount; s++) {
        final c = nearest[s];
        sum0[c] += sampleBuf[s * 3];
        sum1[c] += sampleBuf[s * 3 + 1];
        sum2[c] += sampleBuf[s * 3 + 2];
        counts[c]++;
      }

      var maxShift = 0.0;
      for (var c = 0; c < k; c++) {
        if (counts[c] == 0) continue;
        final inv = 1.0 / counts[c];
        final n0 = sum0[c] * inv;
        final n1 = sum1[c] * inv;
        final n2 = sum2[c] * inv;
        final shift = (n0 - centroidsBuf[c * 3]).abs() +
            (n1 - centroidsBuf[c * 3 + 1]).abs() +
            (n2 - centroidsBuf[c * 3 + 2]).abs();
        if (shift > maxShift) maxShift = shift;
        centroidsBuf[c * 3] = n0;
        centroidsBuf[c * 3 + 1] = n1;
        centroidsBuf[c * 3 + 2] = n2;
      }
      if (maxShift < 1e-3) break;
    }

    final allArr = np.NDArray<np.Float32>.fromTypedData(
      features,
      [n, 3],
      np.DType.float32,
    );
    final finalCentroids = np.NDArray<np.Float32>.fromTypedData(
      centroidsBuf,
      [k, 3],
      np.DType.float32,
    );
    final allDists = np.cdist(
      allArr,
      finalCentroids,
      metric: np.DistanceMetric.euclidean,
    );
    final allNearest = np.argmin(allDists, axis: 1).toTypedData();
    final labels = Int32List(n);
    for (var i = 0; i < n; i++) {
      labels[i] = allNearest[i];
    }
    return labels;
  }

  Int32List _applyEdgeWalls(
    Int32List colorLabels,
    Float32List sobel,
    int w,
    int h, {
    required double detail,
  }) {
    final n = w * h;
    var sum = 0.0;
    var sumSq = 0.0;
    for (var i = 0; i < n; i++) {
      final v = sobel[i];
      sum += v;
      sumSq += v * v;
    }
    final mean = sum / n;
    final std = math.sqrt(math.max(0.0, sumSq / n - mean * mean));
    final wallThresh = math.max(0.32, mean + std * (1.35 - detail * 0.40));

    final isWall = Uint8List(n);
    var wallCount = 0;
    for (var y = 1; y < h - 1; y++) {
      final row = y * w;
      for (var x = 1; x < w - 1; x++) {
        final idx = row + x;
        if (sobel[idx] >= wallThresh) {
          isWall[idx] = 1;
          wallCount++;
        }
      }
    }

    if (wallCount < 20 || wallCount > n * 0.35) {
      return colorLabels;
    }

    final out = Int32List(n)..fillRange(0, n, -1);
    final queue = Int32List(n);
    var nextComp = 0;

    for (var start = 0; start < n; start++) {
      if (isWall[start] != 0 || out[start] != -1) continue;
      final targetColor = colorLabels[start];
      final id = nextComp++;
      out[start] = id;
      var qh = 0;
      var qt = 0;
      queue[qt++] = start;
      while (qh < qt) {
        final idx = queue[qh++];
        final x = idx % w;
        final y = idx ~/ w;
        if (x > 0) {
          final nb = idx - 1;
          if (isWall[nb] == 0 && out[nb] == -1 && colorLabels[nb] == targetColor) {
            out[nb] = id;
            queue[qt++] = nb;
          }
        }
        if (x + 1 < w) {
          final nb = idx + 1;
          if (isWall[nb] == 0 && out[nb] == -1 && colorLabels[nb] == targetColor) {
            out[nb] = id;
            queue[qt++] = nb;
          }
        }
        if (y > 0) {
          final nb = idx - w;
          if (isWall[nb] == 0 && out[nb] == -1 && colorLabels[nb] == targetColor) {
            out[nb] = id;
            queue[qt++] = nb;
          }
        }
        if (y + 1 < h) {
          final nb = idx + w;
          if (isWall[nb] == 0 && out[nb] == -1 && colorLabels[nb] == targetColor) {
            out[nb] = id;
            queue[qt++] = nb;
          }
        }
      }
    }

    if (nextComp == 0) return colorLabels;

    var qh = 0;
    var qt = 0;
    for (var y = 0; y < h; y++) {
      final row = y * w;
      for (var x = 0; x < w; x++) {
        final idx = row + x;
        if (out[idx] == -1) continue;
        final hasUnlabeledNeighbor =
            (x > 0 && out[idx - 1] == -1) ||
            (x + 1 < w && out[idx + 1] == -1) ||
            (y > 0 && out[idx - w] == -1) ||
            (y + 1 < h && out[idx + w] == -1);
        if (hasUnlabeledNeighbor) {
          queue[qt++] = idx;
        }
      }
    }

    while (qh < qt) {
      final idx = queue[qh++];
      final label = out[idx];
      final x = idx % w;
      final y = idx ~/ w;
      if (x > 0 && out[idx - 1] == -1) {
        out[idx - 1] = label;
        queue[qt++] = idx - 1;
      }
      if (x + 1 < w && out[idx + 1] == -1) {
        out[idx + 1] = label;
        queue[qt++] = idx + 1;
      }
      if (y > 0 && out[idx - w] == -1) {
        out[idx - w] = label;
        queue[qt++] = idx - w;
      }
      if (y + 1 < h && out[idx + w] == -1) {
        out[idx + w] = label;
        queue[qt++] = idx + w;
      }
    }

    for (var i = 0; i < n; i++) {
      if (out[i] == -1) out[i] = colorLabels[i];
    }
    return out;
  }

  Int32List _majoritySmooth(
    Int32List src,
    int w,
    int h, {
    required int passes,
  }) {
    var cur = Int32List.fromList(src);
    var next = Int32List(src.length);
    final counts = <int, int>{};

    for (var pass = 0; pass < passes; pass++) {
      for (var y = 0; y < h; y++) {
        final yMin = math.max(0, y - 1);
        final yMax = math.min(h - 1, y + 1);
        for (var x = 0; x < w; x++) {
          final idx = y * w + x;
          final center = cur[idx];
          counts.clear();
          final xMin = math.max(0, x - 1);
          final xMax = math.min(w - 1, x + 1);
          var bestLabel = center;
          var bestCount = 0;
          var centerCount = 0;
          for (var ny = yMin; ny <= yMax; ny++) {
            final rowOff = ny * w;
            for (var nx = xMin; nx <= xMax; nx++) {
              final l = cur[rowOff + nx];
              final c = (counts[l] ?? 0) + 1;
              counts[l] = c;
              if (l == center) centerCount = c;
              if (c > bestCount) {
                bestCount = c;
                bestLabel = l;
              }
            }
          }
          next[idx] = (bestCount >= 5 && bestCount > centerCount)
              ? bestLabel
              : center;
        }
      }
      final tmp = cur;
      cur = next;
      next = tmp;
    }
    return cur;
  }

  /// Boundary-edge-weighted hierarchical region merging:
  /// Eliminates fake topographic contours across smooth lighting gradients
  /// (walls, floors, cheeks) by merging adjacent regions whose shared border
  /// has weak Sobel edge strength, while keeping sharp real-object edges!
  ({Int32List compGrid, List<_ComponentInfo> components}) _segmentAndMergeByEdge(
    Int32List labels,
    Float32List rOut,
    Float32List gOut,
    Float32List bOut,
    Float32List sobel,
    int w,
    int h, {
    required int minArea,
    required int maxRegions,
    required double detail,
  }) {
    final seg = _extractComponents(labels, rOut, gOut, bOut, w, h);
    final grid = seg.grid;
    final comps = seg.components;
    final numComps = comps.length;
    if (numComps <= 1) {
      return (compGrid: grid, components: comps);
    }

    final parent = Int32List(numComps);
    final area = Int32List(numComps);
    final perimeter = Int32List(numComps);
    final sumR = Float64List(numComps);
    final sumG = Float64List(numComps);
    final sumB = Float64List(numComps);
    final active = List<bool>.filled(numComps, true);
    final adjLen = List<Map<int, int>>.generate(numComps, (_) => {});
    final adjEdge = List<Map<int, double>>.generate(numComps, (_) => {});

    for (var i = 0; i < numComps; i++) {
      parent[i] = i;
      area[i] = comps[i].area;
      sumR[i] = comps[i].meanR * comps[i].area;
      sumG[i] = comps[i].meanG * comps[i].area;
      sumB[i] = comps[i].meanB * comps[i].area;
    }

    int find(int x) {
      var r = x;
      while (parent[r] != r) {
        r = parent[r];
      }
      var c = x;
      while (parent[c] != r) {
        final next = parent[c];
        parent[c] = r;
        c = next;
      }
      return r;
    }

    for (var y = 0; y < h; y++) {
      final row = y * w;
      for (var x = 0; x < w; x++) {
        final idx = row + x;
        final a = grid[idx];
        if (x == 0 || x == w - 1) perimeter[a]++;
        if (y == 0 || y == h - 1) perimeter[a]++;
        if (x + 1 < w) {
          final b = grid[idx + 1];
          if (a != b) {
            final e = math.max(sobel[idx], sobel[idx + 1]);
            perimeter[a]++;
            perimeter[b]++;
            adjLen[a][b] = (adjLen[a][b] ?? 0) + 1;
            adjLen[b][a] = (adjLen[b][a] ?? 0) + 1;
            adjEdge[a][b] = (adjEdge[a][b] ?? 0.0) + e;
            adjEdge[b][a] = (adjEdge[b][a] ?? 0.0) + e;
          }
        }
        if (y + 1 < h) {
          final b = grid[idx + w];
          if (a != b) {
            final e = math.max(sobel[idx], sobel[idx + w]);
            perimeter[a]++;
            perimeter[b]++;
            adjLen[a][b] = (adjLen[a][b] ?? 0) + 1;
            adjLen[b][a] = (adjLen[b][a] ?? 0) + 1;
            adjEdge[a][b] = (adjEdge[a][b] ?? 0.0) + e;
            adjEdge[b][a] = (adjEdge[b][a] ?? 0.0) + e;
          }
        }
      }
    }

    var activeCount = numComps;

    void mergeInto(int small, int target) {
      small = find(small);
      target = find(target);
      if (small == target) return;
      final shared = adjLen[target][small] ?? 0;
      parent[small] = target;
      active[small] = false;
      activeCount--;
      area[target] += area[small];
      perimeter[target] = math.max(
        4,
        perimeter[target] + perimeter[small] - 2 * shared,
      );
      sumR[target] += sumR[small];
      sumG[target] += sumG[small];
      sumB[target] += sumB[small];

      adjLen[target].remove(small);
      adjEdge[target].remove(small);
      for (final entry in adjLen[small].entries) {
        final nb = find(entry.key);
        if (nb == target || !active[nb]) continue;
        final len = entry.value;
        final edgeSum = adjEdge[small][entry.key] ?? 0.0;
        adjLen[target][nb] = (adjLen[target][nb] ?? 0) + len;
        adjEdge[target][nb] = (adjEdge[target][nb] ?? 0.0) + edgeSum;
        adjLen[nb].remove(small);
        adjEdge[nb].remove(small);
        adjLen[nb][target] = (adjLen[nb][target] ?? 0) + len;
        adjEdge[nb][target] = (adjEdge[nb][target] ?? 0.0) + edgeSum;
      }
      adjLen[small].clear();
      adjEdge[small].clear();
    }

    double colorDist(int a, int b) {
      final dr = sumR[a] / area[a] - sumR[b] / area[b];
      final dg = sumG[a] / area[a] - sumG[b] / area[b];
      final db = sumB[a] / area[a] - sumB[b] / area[b];
      return math.sqrt(dr * dr + dg * dg + db * db);
    }

    double boundaryStrength(int a, int b) {
      final len = adjLen[a][b] ?? 1;
      final eSum = adjEdge[a][b] ?? 0.0;
      return eSum / math.max(1, len);
    }

    int? bestNeighbor(int id) {
      int? best;
      var bestCost = double.infinity;
      for (final entry in adjLen[id].entries) {
        final nb = find(entry.key);
        if (nb == id || !active[nb]) continue;
        final border = entry.value;
        final cDist = colorDist(id, nb);
        final bEdge = boundaryStrength(id, nb);
        // Strongly prefer merging across WEAK Sobel edges + similar color!
        final cost = (bEdge * 1.4 + cDist * 0.7 + 0.03) /
            (1.0 + 0.05 * math.sqrt(border));
        if (cost < bestCost) {
          bestCost = cost;
          best = nb;
        }
      }
      return best;
    }

    // Pass 1: Merge tiny speckles & 1px noise ribbons first.
    final order = List<int>.generate(numComps, (i) => i)
      ..sort((a, b) => area[a].compareTo(area[b]));
    for (final rawId in order) {
      if (activeCount <= 8) break;
      final id = find(rawId);
      if (!active[id]) continue;
      final avgThickness = area[id] / math.max(1, perimeter[id]);
      final isTiny = area[id] < minArea;
      final isThinRibbon = avgThickness < 1.35 && area[id] < (w * h * 0.02);
      if (!isTiny && !isThinRibbon) continue;
      final nb = bestNeighbor(id);
      if (nb != null) mergeInto(id, nb);
    }

    // Pass 2: Merge smooth-gradient fake boundaries (walls, floors, soft cheek
    // shading) where mean boundary Sobel strength is weak AND colors are close.
    final weakEdgeThresh = 0.30 - detail * 0.10;
    var mergedAny = true;
    while (mergedAny && activeCount > 8) {
      mergedAny = false;
      var pickA = -1;
      var pickB = -1;
      var bestRatio = 1.0;
      for (var i = 0; i < numComps; i++) {
        if (!active[i]) continue;
        for (final entry in adjLen[i].entries) {
          final nb = find(entry.key);
          if (nb <= i || !active[nb]) continue;
          final bEdge = boundaryStrength(i, nb);
          final cDist = colorDist(i, nb);
          // Very similar colors (e.g., lit cheek vs shaded cheek) tolerate a
          // slightly higher soft-shadow gradient before staying split.
          final limit = cDist < 0.22 ? weakEdgeThresh * 1.25 : weakEdgeThresh;
          if (bEdge < limit && cDist < 0.34) {
            final ratio = bEdge / limit;
            if (ratio < bestRatio) {
              bestRatio = ratio;
              pickA = i;
              pickB = nb;
            }
          }
        }
      }
      if (pickA != -1 && pickB != -1) {
        if (area[pickA] < area[pickB]) {
          mergeInto(pickA, pickB);
        } else {
          mergeInto(pickB, pickA);
        }
        mergedAny = true;
      }
    }

    // Pass 3: Cap total region count by merging weakest-edge/smallest pairs.
    while (activeCount > maxRegions) {
      var pick = -1;
      var pickNb = -1;
      var bestScore = double.infinity;
      for (var i = 0; i < numComps; i++) {
        if (!active[i]) continue;
        final nb = bestNeighbor(i);
        if (nb == null) continue;
        final bEdge = boundaryStrength(i, nb);
        final score = math.sqrt(area[i]) * (bEdge * 1.4 + colorDist(i, nb) + 0.04);
        if (score < bestScore) {
          bestScore = score;
          pick = i;
          pickNb = nb;
        }
      }
      if (pick == -1 || pickNb == -1) break;
      mergeInto(pick, pickNb);
    }

    for (var i = 0; i < grid.length; i++) {
      grid[i] = find(grid[i]);
    }
    return (compGrid: grid, components: comps);
  }

  ({Int32List grid, List<_ComponentInfo> components}) _extractComponents(
    Int32List labels,
    Float32List rOut,
    Float32List gOut,
    Float32List bOut,
    int w,
    int h,
  ) {
    final n = w * h;
    final compGrid = Int32List(n)..fillRange(0, n, -1);
    final components = <_ComponentInfo>[];
    final queue = Int32List(n);

    var nextId = 0;
    for (var start = 0; start < n; start++) {
      if (compGrid[start] != -1) continue;
      final targetLabel = labels[start];
      final id = nextId++;
      compGrid[start] = id;
      var qHead = 0;
      var qTail = 0;
      queue[qTail++] = start;

      var count = 0;
      var sr = 0.0;
      var sg = 0.0;
      var sb = 0.0;

      while (qHead < qTail) {
        final idx = queue[qHead++];
        count++;
        sr += rOut[idx];
        sg += gOut[idx];
        sb += bOut[idx];

        final x = idx % w;
        final y = idx ~/ w;
        if (x > 0) {
          final nb = idx - 1;
          if (compGrid[nb] == -1 && labels[nb] == targetLabel) {
            compGrid[nb] = id;
            queue[qTail++] = nb;
          }
        }
        if (x + 1 < w) {
          final nb = idx + 1;
          if (compGrid[nb] == -1 && labels[nb] == targetLabel) {
            compGrid[nb] = id;
            queue[qTail++] = nb;
          }
        }
        if (y > 0) {
          final nb = idx - w;
          if (compGrid[nb] == -1 && labels[nb] == targetLabel) {
            compGrid[nb] = id;
            queue[qTail++] = nb;
          }
        }
        if (y + 1 < h) {
          final nb = idx + w;
          if (compGrid[nb] == -1 && labels[nb] == targetLabel) {
            compGrid[nb] = id;
            queue[qTail++] = nb;
          }
        }
      }

      components.add(
        _ComponentInfo(
          id: id,
          area: count,
          meanR: sr / count,
          meanG: sg / count,
          meanB: sb / count,
        ),
      );
    }

    return (grid: compGrid, components: components);
  }

  /// Exact crack-edge boundary tracing preserving ALL closed loops (outer + holes).
  List<({double absArea, List<(double, double)> pts})> _traceAllLoops(
    Int32List grid,
    int w,
    int h,
    int regionId,
  ) {
    final stride = w + 1;
    final outgoing = HashMap<int, List<int>>();

    void addEdge(int x0, int y0, int x1, int y1) {
      final from = y0 * stride + x0;
      final to = y1 * stride + x1;
      (outgoing[from] ??= <int>[]).add(to);
    }

    for (var y = 0; y < h; y++) {
      final row = y * w;
      for (var x = 0; x < w; x++) {
        if (grid[row + x] != regionId) continue;
        if (y == 0 || grid[row - w + x] != regionId) addEdge(x, y, x + 1, y);
        if (x + 1 == w || grid[row + x + 1] != regionId) {
          addEdge(x + 1, y, x + 1, y + 1);
        }
        if (y + 1 == h || grid[row + w + x] != regionId) {
          addEdge(x + 1, y + 1, x, y + 1);
        }
        if (x == 0 || grid[row + x - 1] != regionId) addEdge(x, y + 1, x, y);
      }
    }

    final loops = <({double absArea, List<(double, double)> pts})>[];

    while (outgoing.isNotEmpty) {
      final start = outgoing.keys.first;
      final firstList = outgoing[start]!;
      var cur = start;
      var next = firstList.removeLast();
      if (firstList.isEmpty) outgoing.remove(start);

      final pts = <(double, double)>[
        ((start % stride).toDouble(), (start ~/ stride).toDouble()),
      ];
      var prevDx = (next % stride) - (start % stride);
      var prevDy = (next ~/ stride) - (start ~/ stride);
      cur = next;

      var guard = 0;
      final maxSteps = (w + 1) * (h + 1) * 4;
      while (cur != start && guard++ < maxSteps) {
        final cx = cur % stride;
        final cy = cur ~/ stride;
        pts.add((cx.toDouble(), cy.toDouble()));
        final candidates = outgoing[cur];
        if (candidates == null || candidates.isEmpty) break;

        int chosenIdx = 0;
        if (candidates.length > 1) {
          var bestTurn = -999;
          for (var i = 0; i < candidates.length; i++) {
            final tx = candidates[i] % stride;
            final ty = candidates[i] ~/ stride;
            final dx = tx - cx;
            final dy = ty - cy;
            final cross = prevDx * dy - prevDy * dx;
            final dot = prevDx * dx + prevDy * dy;
            final score = cross > 0 ? 3 : (dot > 0 ? 2 : 1);
            if (score > bestTurn) {
              bestTurn = score;
              chosenIdx = i;
            }
          }
        }
        final nxt = candidates.removeAt(chosenIdx);
        if (candidates.isEmpty) outgoing.remove(cur);
        prevDx = (nxt % stride) - cx;
        prevDy = (nxt ~/ stride) - cy;
        cur = nxt;
      }

      if (pts.length >= 3) {
        final pruned = _removeCollinear(pts);
        final absArea = _polygonArea(pruned).abs();
        if (absArea >= 4.0) {
          loops.add((absArea: absArea, pts: pruned));
        }
      }
    }

    loops.sort((a, b) => b.absArea.compareTo(a.absArea));
    return loops;
  }

  List<(double, double)> _removeCollinear(List<(double, double)> pts) {
    if (pts.length <= 3) return pts;
    final out = <(double, double)>[];
    final n = pts.length;
    for (var i = 0; i < n; i++) {
      final prev = pts[(i - 1 + n) % n];
      final cur = pts[i];
      final next = pts[(i + 1) % n];
      final cross =
          (cur.$1 - prev.$1) * (next.$2 - cur.$2) -
          (cur.$2 - prev.$2) * (next.$1 - cur.$1);
      if (cross.abs() > 1e-6) out.add(cur);
    }
    return out.length >= 3 ? out : pts;
  }

  double _polygonArea(List<(double, double)> pts) {
    var sum = 0.0;
    final n = pts.length;
    for (var i = 0; i < n; i++) {
      final a = pts[i];
      final b = pts[(i + 1) % n];
      sum += a.$1 * b.$2 - b.$1 * a.$2;
    }
    return sum * 0.5;
  }

  bool _isCornerPoint((double, double) p, int w, int h) {
    final onX = p.$1 <= 0.001 || p.$1 >= w - 0.001;
    final onY = p.$2 <= 0.001 || p.$2 >= h - 0.001;
    return onX && onY;
  }

  List<(double, double)> _rdpClosed(
    List<(double, double)> pts,
    double epsilon,
    int w,
    int h,
  ) {
    if (pts.length <= 4) return pts;
    var maxDist = -1.0;
    var splitIdx = pts.length ~/ 2;
    final p0 = pts.first;
    for (var i = 1; i < pts.length; i++) {
      final dx = pts[i].$1 - p0.$1;
      final dy = pts[i].$2 - p0.$2;
      final d = dx * dx + dy * dy;
      if (d > maxDist) {
        maxDist = d;
        splitIdx = i;
      }
    }

    final firstHalf = _rdpOpen(pts.sublist(0, splitIdx + 1), epsilon, w, h);
    final secondHalf = _rdpOpen(
      [...pts.sublist(splitIdx), pts.first],
      epsilon,
      w,
      h,
    );

    final merged = <(double, double)>[
      ...firstHalf,
      ...secondHalf.sublist(1, secondHalf.length - 1),
    ];
    return merged.length >= 3 ? merged : pts;
  }

  List<(double, double)> _rdpOpen(
    List<(double, double)> pts,
    double epsilon,
    int w,
    int h,
  ) {
    if (pts.length <= 2) return pts;
    final a = pts.first;
    final b = pts.last;
    var maxDist = -1.0;
    var maxIdx = 0;

    for (var i = 1; i < pts.length - 1; i++) {
      if (_isCornerPoint(pts[i], w, h)) {
        maxDist = epsilon + 100.0;
        maxIdx = i;
        break;
      }
      final dist = _pointToSegmentDist(pts[i], a, b);
      if (dist > maxDist) {
        maxDist = dist;
        maxIdx = i;
      }
    }

    if (maxDist > epsilon) {
      final left = _rdpOpen(pts.sublist(0, maxIdx + 1), epsilon, w, h);
      final right = _rdpOpen(pts.sublist(maxIdx), epsilon, w, h);
      return [...left.sublist(0, left.length - 1), ...right];
    }
    return [a, b];
  }

  double _pointToSegmentDist(
    (double, double) p,
    (double, double) a,
    (double, double) b,
  ) {
    final dx = b.$1 - a.$1;
    final dy = b.$2 - a.$2;
    final lenSq = dx * dx + dy * dy;
    if (lenSq < 1e-9) {
      final ex = p.$1 - a.$1;
      final ey = p.$2 - a.$2;
      return math.sqrt(ex * ex + ey * ey);
    }
    final t = (((p.$1 - a.$1) * dx + (p.$2 - a.$2) * dy) / lenSq).clamp(0.0, 1.0);
    final projX = a.$1 + t * dx;
    final projY = a.$2 + t * dy;
    final fx = p.$1 - projX;
    final fy = p.$2 - projY;
    return math.sqrt(fx * fx + fy * fy);
  }

  /// Canny-style directional Non-Maximum Suppression + dual-threshold
  /// hysteresis tracing on the `ndarray` Sobel + XDoG ink field.
  ///
  /// Produces crisp, faithful 1px-thin coloring-book lines for eyes, eyebrows,
  /// nose, lips, hands, hair strands, corset laces, belt buckles, and motifs!
  List<ExtractedDetailLine> _extractCrispInkLines(
    Float32List ink,
    Float32List gx,
    Float32List gy,
    Int32List compGrid,
    int w,
    int h, {
    required double detail,
  }) {
    final n = w * h;
    var sum = 0.0;
    var sumSq = 0.0;
    for (var i = 0; i < n; i++) {
      final v = ink[i];
      sum += v;
      sumSq += v * v;
    }
    final mean = sum / n;
    final std = math.sqrt(math.max(0.0, sumSq / n - mean * mean));

    final highThresh = math.max(0.20, mean + std * (1.05 - detail * 0.42));
    final lowThresh = highThresh * 0.48;

    // 1. Directional Non-Maximum Suppression along quantized 4-sector gradient.
    final nms = Float32List(n);
    for (var y = 2; y < h - 2; y++) {
      final row = y * w;
      for (var x = 2; x < w - 2; x++) {
        final idx = row + x;
        final v = ink[idx];
        if (v < lowThresh) continue;

        final ax = gx[idx].abs();
        final ay = gy[idx].abs();
        double n1;
        double n2;
        if (ax > ay * 2.414) {
          // Horizontal gradient -> vertical edge -> compare left & right
          n1 = ink[idx - 1];
          n2 = ink[idx + 1];
        } else if (ay > ax * 2.414) {
          // Vertical gradient -> horizontal edge -> compare up & down
          n1 = ink[idx - w];
          n2 = ink[idx + w];
        } else if ((gx[idx] >= 0) == (gy[idx] >= 0)) {
          // 45° diagonal
          n1 = ink[idx - w - 1];
          n2 = ink[idx + w + 1];
        } else {
          // 135° diagonal
          n1 = ink[idx - w + 1];
          n2 = ink[idx + w - 1];
        }
        if (v >= n1 && v >= n2) {
          nms[idx] = v;
        }
      }
    }

    // 2. Hysteresis BFS: keep weak NMS ridge pixels connected to strong seeds.
    final strong = Uint8List(n);
    final queue = Int32List(n);
    var qh = 0;
    var qt = 0;

    for (var y = 2; y < h - 2; y++) {
      final row = y * w;
      for (var x = 2; x < w - 2; x++) {
        final idx = row + x;
        if (nms[idx] >= highThresh) {
          strong[idx] = 1;
          queue[qt++] = idx;
        }
      }
    }

    const dirs = [
      (1, 0),
      (1, 1),
      (0, 1),
      (-1, 1),
      (-1, 0),
      (-1, -1),
      (0, -1),
      (1, -1),
    ];

    while (qh < qt) {
      final idx = queue[qh++];
      final cx = idx % w;
      final cy = idx ~/ w;
      for (final (dx, dy) in dirs) {
        final nx = cx + dx;
        final ny = cy + dy;
        if (nx < 2 || nx >= w - 2 || ny < 2 || ny >= h - 2) continue;
        final nb = ny * w + nx;
        if (strong[nb] == 0 && nms[nb] >= lowThresh) {
          strong[nb] = 1;
          queue[qt++] = nb;
        }
      }
    }

    // Suppress ONLY exact 1px region-boundary overlap so we keep crisp eyes,
    // lashes, laces, and motifs while avoiding double-thick region edges.
    final onRegionBorder = Uint8List(n);
    for (var y = 1; y < h - 1; y++) {
      final row = y * w;
      for (var x = 1; x < w - 1; x++) {
        final idx = row + x;
        final c = compGrid[idx];
        if (compGrid[idx - 1] != c ||
            compGrid[idx + 1] != c ||
            compGrid[idx - w] != c ||
            compGrid[idx + w] != c) {
          onRegionBorder[idx] = 1;
        }
      }
    }

    // 3. Trace clean 8-connected ink chains (extending from both ends!).
    final visited = Uint8List(n);
    final chains = <(double score, List<(double, double)> pts)>[];

    for (var y = 2; y < h - 2; y++) {
      for (var x = 2; x < w - 2; x++) {
        final start = y * w + x;
        if (strong[start] == 0 || visited[start] != 0 || onRegionBorder[start] != 0) {
          continue;
        }

        visited[start] = 1;
        final forward = <(double, double)>[(x + 0.5, y + 0.5)];
        var score = nms[start];

        void walkFrom(int sx, int sy, List<(double, double)> outList) {
          var cx = sx;
          var cy = sy;
          while (outList.length < 110) {
            var bestIdx = -1;
            var bestVal = -1.0;
            var bx = cx;
            var by = cy;
            for (final (dx, dy) in dirs) {
              final nx = cx + dx;
              final ny = cy + dy;
              if (nx < 2 || nx >= w - 2 || ny < 2 || ny >= h - 2) continue;
              final nIdx = ny * w + nx;
              if (strong[nIdx] != 0 &&
                  visited[nIdx] == 0 &&
                  onRegionBorder[nIdx] == 0) {
                final val = nms[nIdx];
                if (val > bestVal) {
                  bestVal = val;
                  bestIdx = nIdx;
                  bx = nx;
                  by = ny;
                }
              }
            }
            if (bestIdx == -1) break;
            visited[bestIdx] = 1;
            cx = bx;
            cy = by;
            score += bestVal;
            outList.add((cx + 0.5, cy + 0.5));
          }
        }

        walkFrom(x, y, forward);
        final backward = <(double, double)>[];
        walkFrom(x, y, backward);

        final full = <(double, double)>[
          ...backward.reversed,
          ...forward,
        ];
        if (full.length >= 4) {
          chains.add((score, full));
        }
      }
    }

    chains.sort((a, b) => b.$1.compareTo(a.$1));
    final maxLines = (75 + (detail * 85).round()).clamp(75, 160);
    final rdpEps = 0.85 * (w / 224.0);
    final result = <ExtractedDetailLine>[];

    for (final (_, rawChain) in chains.take(maxLines)) {
      final simp = _rdpOpen(rawChain, rdpEps, w, h);
      if (simp.length < 2) continue;
      final flat = <double>[];
      for (final p in simp) {
        flat.add(_round4((p.$1 / w).clamp(0.0, 1.0)));
        flat.add(_round4((p.$2 / h).clamp(0.0, 1.0)));
      }
      result.add(ExtractedDetailLine(points: flat, strokeWidth: 1.55));
    }

    return result;
  }

  double _round4(double v) => (v * 10000).round() / 10000.0;
}

class _ComponentInfo {
  const _ComponentInfo({
    required this.id,
    required this.area,
    required this.meanR,
    required this.meanG,
    required this.meanB,
  });

  final int id;
  final int area;
  final double meanR;
  final double meanG;
  final double meanB;
}
