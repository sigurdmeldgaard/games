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
  });

  final String id;

  /// One or more closed loops, each a flat `[x0, y0, x1, y1, ...]` list
  /// normalized to `[0..1]`. Loop 0 is the largest outer boundary; subsequent
  /// loops are inner holes (or secondary rings) punched out via `evenOdd`.
  final List<List<double>> loops;
  final int pixelArea;
  final List<int> meanRgb;

  /// Outer loop shorthand (loop 0).
  List<double> get points => loops.isNotEmpty ? loops.first : const [];

  Map<String, Object> toJson() => {
        'id': id,
        'loops': loops,
        'area': pixelArea,
        'rgb': meanRgb,
      };
}

/// Decorative interior edge line (e.g., eyes, eyebrows, smile, whiskers)
/// extracted from Sobel/DoG edges inside large simplified regions.
class ExtractedDetailLine {
  const ExtractedDetailLine({
    required this.points,
    this.strokeWidth = 1.8,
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

/// Converts a raw RGBA image into simplified, leak-proof closed coloring-book
/// vector regions and crisp interior detail lines using `package:ndarray`.
///
/// Pipeline:
/// 1. Normalize RGBA -> `[H, W]` `Float32` channels with gentle auto-levels
///    contrast stretching so indoor/low-contrast photos separate cleanly.
/// 2. 2-pass edge-preserving **guided filter** via `ndarray.pad` + separable
///    `ndarray.convolve2d` + Highway SIMD ufuncs (`multiply`, `subtract`,
///    `divide`, `add`) to flatten noisy textures while keeping object edges.
/// 3. **Sobel gradient + Difference-of-Gaussians** via `ndarray.convolve2d`
///    for crisp interior feature lines (eyes, smile, whiskers).
/// 4. Perceptual opponent-color **K-means quantization** via `ndarray.cdist` +
///    `ndarray.argmin`.
/// 5. Majority spatial smoothing + 4-connected component labeling + merging of
///    tiny speckles and thin 1-2px anti-aliased boundary ribbons.
/// 6. Exact crack-edge contour tracing preserving **all loops (outer + inner
///    holes)** -> Ramer-Douglas-Peucker simplification -> border-pinned Chaikin
///    curve smoothing -> normalized `[0..1]` multi-loop polygons rendered with
///    `PathFillType.evenOdd`.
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

    // Run all tensor math inside a deterministic NDArray memory scope so C/Wasm
    // buffers are freed immediately upon completion.
    final stage = np.NDArray.scope(() {
      final rRaw = Float32List(n);
      final gRaw = Float32List(n);
      final bRaw = Float32List(n);

      // Compute 2nd..98th percentile luminance for gentle auto-contrast stretch
      // so dim or washed-out phone photos still produce clear color regions.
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
      final span = math.max(0.25, (hiBin - loBin) / 255.0);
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

      // Edge-preserving guided filter (2 passes) for flat cartoon regions.
      final filterRadius = d < 0.35 ? 5 : (d < 0.72 ? 4 : 3);
      final eps = 0.026 - d * 0.016;

      var rSmooth = _guidedFilter(lum0, rArr, filterRadius, eps);
      var gSmooth = _guidedFilter(lum0, gArr, filterRadius, eps);
      var bSmooth = _guidedFilter(lum0, bArr, filterRadius, eps);

      final lum1 = np.add(
        np.add(rSmooth * 0.299, gSmooth * 0.587),
        bSmooth * 0.114,
      );
      rSmooth = _guidedFilter(
        lum1,
        rSmooth,
        math.max(2, filterRadius - 1),
        eps * 0.65,
      );
      gSmooth = _guidedFilter(
        lum1,
        gSmooth,
        math.max(2, filterRadius - 1),
        eps * 0.65,
      );
      bSmooth = _guidedFilter(
        lum1,
        bSmooth,
        math.max(2, filterRadius - 1),
        eps * 0.65,
      );

      final lumSmooth = np.add(
        np.add(rSmooth * 0.299, gSmooth * 0.587),
        bSmooth * 0.114,
      );

      // Sobel gradient magnitude + DoG via ndarray.convolve2d for inner detail lines.
      Float32List? edgeStrength;
      if (includeInnerLines) {
        final gx = _convolveSame3x3(lumSmooth, _sobelX);
        final gy = _convolveSame3x3(lumSmooth, _sobelY);
        final sobelMag = np.sqrt(
          np.add(np.multiply(gx, gx), np.multiply(gy, gy)),
        );

        // DoG: positive where pixels are darker than local surroundings (eyes/smile/ink).
        final blurSmall = _boxMean(lum0, 1);
        final blurLarge = _boxMean(lum0, 3);
        final dog = np.subtract(blurLarge, blurSmall);

        // Combine Sobel edges with dark-feature DoG boost.
        final zeroArr = np.NDArray.zeros(const [1, 1], np.DType.float32);
        final combined = np.add(sobelMag * 0.75, np.maximum(dog, zeroArr) * 2.2);
        edgeStrength = combined.toTypedData();
      }

      // Extract smoothed RGB floats for k-means quantization & region mean colors.
      final rOut = rSmooth.toTypedData();
      final gOut = gSmooth.toTypedData();
      final bOut = bSmooth.toTypedData();

      // Build perceptual opponent-color feature matrix [N, 3] for k-means via cdist.
      final features = Float32List(n * 3);
      for (var i = 0; i < n; i++) {
        final r = rOut[i].clamp(0.0, 1.0);
        final g = gOut[i].clamp(0.0, 1.0);
        final b = bOut[i].clamp(0.0, 1.0);
        final l = 0.299 * r + 0.587 * g + 0.114 * b;
        features[i * 3] = l * 1.35;
        features[i * 3 + 1] = (r - g) * 0.95;
        features[i * 3 + 2] = ((r + g) * 0.5 - b) * 0.85;
      }

      final k = (5 + (d * 5).round()).clamp(5, 10);
      final labels = _kmeansQuantize(features, n, k);

      return (
        labels: labels,
        rOut: rOut,
        gOut: gOut,
        bOut: bOut,
        edgeStrength: edgeStrength,
      );
    });

    // Spatial majority filter to remove isolated speckles and round corners.
    var labels = _majoritySmooth(stage.labels, width, height, passes: 2);

    // Connected-component labeling + area/ribbon/color-aware region merging.
    final minArea = (n * (0.0115 - d * 0.0085)).round().clamp(30, 520);
    final maxRegions = (16 + (d * 38).round()).clamp(16, 54);
    final merged = _segmentAndMerge(
      labels,
      stage.rOut,
      stage.gOut,
      stage.bOut,
      width,
      height,
      minArea: minArea,
      maxRegions: maxRegions,
    );

    // One gentle majority cleanup pass after merging so seams stay smooth.
    labels = _majoritySmooth(merged.compGrid, width, height, passes: 1);

    // Re-extract clean contiguous components after final majority pass.
    final finalSeg = _extractComponents(
      labels,
      stage.rOut,
      stage.gOut,
      stage.bOut,
      width,
      height,
    );

    // Sort largest-to-smallest (clean painter order + hit-test priority for small details).
    finalSeg.components.sort((a, b) => b.area.compareTo(a.area));

    final rdpEps = 1.55 - d * 0.45;
    final extractedRegions = <ExtractedRegion>[];
    var regionNum = 0;

    for (final comp in finalSeg.components) {
      if (comp.area < 12) continue;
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
        // Keep the outer loop always; keep every inner hole of at least ~9px²
        // so enclosing regions NEVER paint over interior regions!
        if (li > 0 && loop.absArea < 9.0) continue;

        final simplified = _rdpClosed(loop.pts, rdpEps, width, height);
        if (simplified.length < 3) continue;

        final smoothed = _chaikinClosed(simplified, width, height, iterations: 1);
        final flat = <double>[];
        for (final p in smoothed) {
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

    // Fallback: guarantee at least a full-canvas region even for a solid photo.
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

    // Extract crisp interior detail strokes (eyes, smile, small features)
    // away from region borders so we never double-ink outlines.
    final details = <ExtractedDetailLine>[];
    if (includeInnerLines && stage.edgeStrength != null) {
      details.addAll(
        _extractInnerDetailLines(
          stage.edgeStrength!,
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

  /// Deterministic k-means++ quantization powered by `ndarray.cdist` + `argmin`.
  Int32List _kmeansQuantize(Float32List features, int n, int k) {
    final stride = math.max(1, n ~/ 4096);
    final sampleCount = (n + stride - 1) ~/ stride;
    final sampleBuf = Float32List(sampleCount * 3);
    for (var s = 0; s < sampleCount; s++) {
      final srcIdx = s * stride * 3;
      sampleBuf[s * 3] = features[srcIdx];
      sampleBuf[s * 3 + 1] = features[srcIdx + 1];
      sampleBuf[s * 3 + 2] = features[srcIdx + 2];
    }

    // Deterministic farthest-point seeding (k-means++ greedy).
    final centroidsBuf = Float32List(k * 3);
    final firstSample = sampleCount ~/ 2;
    centroidsBuf[0] = sampleBuf[firstSample * 3];
    centroidsBuf[1] = sampleBuf[firstSample * 3 + 1];
    centroidsBuf[2] = sampleBuf[firstSample * 3 + 2];

    final minDistSq = Float64List(sampleCount)
      ..fillRange(0, sampleCount, double.infinity);
    for (var c = 1; c < k; c++) {
      final prev0 = centroidsBuf[(c - 1) * 3];
      final prev1 = centroidsBuf[(c - 1) * 3 + 1];
      final prev2 = centroidsBuf[(c - 1) * 3 + 2];
      var farthestIdx = 0;
      var farthestDist = -1.0;
      for (var s = 0; s < sampleCount; s++) {
        final d0 = sampleBuf[s * 3] - prev0;
        final d1 = sampleBuf[s * 3 + 1] - prev1;
        final d2 = sampleBuf[s * 3 + 2] - prev2;
        final dSq = d0 * d0 + d1 * d1 + d2 * d2;
        if (dSq < minDistSq[s]) minDistSq[s] = dSq;
        if (minDistSq[s] > farthestDist) {
          farthestDist = minDistSq[s];
          farthestIdx = s;
        }
      }
      centroidsBuf[c * 3] = sampleBuf[farthestIdx * 3];
      centroidsBuf[c * 3 + 1] = sampleBuf[farthestIdx * 3 + 1];
      centroidsBuf[c * 3 + 2] = sampleBuf[farthestIdx * 3 + 2];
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

    for (var iter = 0; iter < 8; iter++) {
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

    // Final full-resolution assignment using ndarray.cdist + argmin.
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

  ({Int32List compGrid, List<_ComponentInfo> components}) _segmentAndMerge(
    Int32List labels,
    Float32List rOut,
    Float32List gOut,
    Float32List bOut,
    int w,
    int h, {
    required int minArea,
    required int maxRegions,
  }) {
    final seg = _extractComponents(labels, rOut, gOut, bOut, w, h);
    final grid = seg.grid;
    final comps = seg.components;
    final numComps = comps.length;
    if (numComps <= 1) {
      return (compGrid: grid, components: comps);
    }

    // Build union-find + adjacency border counts + total perimeter.
    final parent = Int32List(numComps);
    final area = Int32List(numComps);
    final perimeter = Int32List(numComps);
    final sumR = Float64List(numComps);
    final sumG = Float64List(numComps);
    final sumB = Float64List(numComps);
    final active = List<bool>.filled(numComps, true);
    final adj = List<Map<int, int>>.generate(numComps, (_) => {});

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
        final a = grid[row + x];
        if (x == 0 || x == w - 1) perimeter[a]++;
        if (y == 0 || y == h - 1) perimeter[a]++;
        if (x + 1 < w) {
          final b = grid[row + x + 1];
          if (a != b) {
            perimeter[a]++;
            perimeter[b]++;
            adj[a][b] = (adj[a][b] ?? 0) + 1;
            adj[b][a] = (adj[b][a] ?? 0) + 1;
          }
        }
        if (y + 1 < h) {
          final b = grid[row + w + x];
          if (a != b) {
            perimeter[a]++;
            perimeter[b]++;
            adj[a][b] = (adj[a][b] ?? 0) + 1;
            adj[b][a] = (adj[b][a] ?? 0) + 1;
          }
        }
      }
    }

    var activeCount = numComps;

    void mergeInto(int small, int target) {
      small = find(small);
      target = find(target);
      if (small == target) return;
      final shared = adj[target][small] ?? 0;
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

      adj[target].remove(small);
      for (final entry in adj[small].entries) {
        final nb = find(entry.key);
        if (nb == target || !active[nb]) continue;
        adj[target][nb] = (adj[target][nb] ?? 0) + entry.value;
        adj[nb].remove(small);
        adj[nb][target] = (adj[nb][target] ?? 0) + entry.value;
      }
      adj[small].clear();
    }

    double colorDist(int a, int b) {
      final dr = sumR[a] / area[a] - sumR[b] / area[b];
      final dg = sumG[a] / area[a] - sumG[b] / area[b];
      final db = sumB[a] / area[a] - sumB[b] / area[b];
      return math.sqrt(dr * dr + dg * dg + db * db);
    }

    int? bestNeighbor(int id) {
      int? best;
      var bestCost = double.infinity;
      for (final entry in adj[id].entries) {
        final nb = find(entry.key);
        if (nb == id || !active[nb]) continue;
        final border = entry.value;
        final cDist = colorDist(id, nb);
        final cost = (cDist + 0.04) / (1.0 + 0.08 * math.sqrt(border));
        if (cost < bestCost) {
          bestCost = cost;
          best = nb;
        }
      }
      return best;
    }

    // Pass 1: merge all tiny speckles AND thin 1-2px anti-aliased boundary
    // halo ribbons (area / perimeter < 1.9px average thickness) smallest-first.
    final order = List<int>.generate(numComps, (i) => i)
      ..sort((a, b) => area[a].compareTo(area[b]));
    for (final rawId in order) {
      if (activeCount <= 5) break;
      final id = find(rawId);
      if (!active[id]) continue;
      final avgThickness = area[id] / math.max(1, perimeter[id]);
      final isTiny = area[id] < minArea;
      final isThinHaloRibbon = avgThickness < 1.85 && area[id] < (w * h * 0.045);
      if (!isTiny && !isThinHaloRibbon) continue;
      final nb = bestNeighbor(id);
      if (nb != null) {
        mergeInto(id, nb);
      }
    }

    // Pass 2: if still above maxRegions, iteratively merge the lowest-cost
    // small region until we reach a clean kid-friendly region count.
    while (activeCount > maxRegions) {
      var pick = -1;
      var pickNb = -1;
      var bestScore = double.infinity;
      for (var i = 0; i < numComps; i++) {
        if (!active[i]) continue;
        final nb = bestNeighbor(i);
        if (nb == null) continue;
        final score = math.sqrt(area[i]) * (colorDist(i, nb) + 0.05);
        if (score < bestScore) {
          bestScore = score;
          pick = i;
          pickNb = nb;
        }
      }
      if (pick == -1 || pickNb == -1) break;
      mergeInto(pick, pickNb);
    }

    // Remap grid to canonical root IDs.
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

  /// Exact crack-edge boundary tracing on the `(w+1) x (h+1)` vertex lattice.
  /// Returns ALL closed loops (outer boundary + every inner hole) sorted by
  /// descending absolute area so loop 0 is the outer boundary.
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
        // Clockwise around the pixel interior (y-down screen coordinates):
        if (y == 0 || grid[row - w + x] != regionId) {
          addEdge(x, y, x + 1, y);
        }
        if (x + 1 == w || grid[row + x + 1] != regionId) {
          addEdge(x + 1, y, x + 1, y + 1);
        }
        if (y + 1 == h || grid[row + w + x] != regionId) {
          addEdge(x + 1, y + 1, x, y + 1);
        }
        if (x == 0 || grid[row + x - 1] != regionId) {
          addEdge(x, y + 1, x, y);
        }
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
      if (cross.abs() > 1e-6) {
        out.add(cur);
      }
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

  bool _isBorderPoint((double, double) p, int w, int h) {
    return p.$1 <= 0.001 ||
        p.$1 >= w - 0.001 ||
        p.$2 <= 0.001 ||
        p.$2 >= h - 0.001;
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

  /// Corner-cutting Chaikin smoothing that keeps canvas-border edges crisp.
  List<(double, double)> _chaikinClosed(
    List<(double, double)> pts,
    int w,
    int h, {
    required int iterations,
  }) {
    var cur = pts;
    for (var it = 0; it < iterations; it++) {
      if (cur.length < 3 || cur.length > 260) break;
      final next = <(double, double)>[];
      final n = cur.length;
      for (var i = 0; i < n; i++) {
        final a = cur[i];
        final b = cur[(i + 1) % n];
        if (_isBorderPoint(a, w, h) && _isBorderPoint(b, w, h)) {
          next.add(a);
          continue;
        }
        if (_isCornerPoint(a, w, h)) {
          next.add(a);
        }
        next.add((a.$1 * 0.75 + b.$1 * 0.25, a.$2 * 0.75 + b.$2 * 0.25));
        next.add((a.$1 * 0.25 + b.$1 * 0.75, a.$2 * 0.25 + b.$2 * 0.75));
      }
      cur = next;
    }
    return cur;
  }

  /// Extracts clean interior feature strokes (eyes, nose, smile, patterns)
  /// from the `ndarray` Sobel+DoG edge strength field while ignoring region
  /// boundary pixels so outlines aren't duplicated.
  List<ExtractedDetailLine> _extractInnerDetailLines(
    Float32List edgeStrength,
    Int32List compGrid,
    int w,
    int h, {
    required double detail,
  }) {
    final n = w * h;
    var sum = 0.0;
    var sumSq = 0.0;
    for (var i = 0; i < n; i++) {
      final v = edgeStrength[i];
      sum += v;
      sumSq += v * v;
    }
    final mean = sum / n;
    final std = math.sqrt(math.max(0.0, sumSq / n - mean * mean));
    final thresh = math.max(0.22, mean + std * (1.75 - detail * 0.45));

    final nearBorder = Uint8List(n);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final idx = y * w + x;
        final c = compGrid[idx];
        var isEdge = x <= 2 || x >= w - 3 || y <= 2 || y >= h - 3;
        if (!isEdge) {
          for (var dy = -2; dy <= 2 && !isEdge; dy++) {
            final row = (y + dy) * w;
            for (var dx = -2; dx <= 2; dx++) {
              if (compGrid[row + x + dx] != c) {
                isEdge = true;
                break;
              }
            }
          }
        }
        if (isEdge) nearBorder[idx] = 1;
      }
    }

    final activeEdge = Uint8List(n);
    for (var y = 2; y < h - 2; y++) {
      for (var x = 2; x < w - 2; x++) {
        final idx = y * w + x;
        if (nearBorder[idx] != 0) continue;
        final v = edgeStrength[idx];
        if (v < thresh) continue;
        final maxH = v >= edgeStrength[idx - 1] && v >= edgeStrength[idx + 1];
        final maxV = v >= edgeStrength[idx - w] && v >= edgeStrength[idx + w];
        if (maxH || maxV) {
          activeEdge[idx] = 1;
        }
      }
    }

    final visited = Uint8List(n);
    final chains = <(double score, List<(double, double)> pts)>[];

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

    for (var y = 2; y < h - 2; y++) {
      for (var x = 2; x < w - 2; x++) {
        final start = y * w + x;
        if (activeEdge[start] == 0 || visited[start] != 0) continue;

        final chain = <(double, double)>[(x + 0.5, y + 0.5)];
        visited[start] = 1;
        var score = edgeStrength[start];

        var cx = x;
        var cy = y;
        while (chain.length < 90) {
          var bestIdx = -1;
          var bestVal = -1.0;
          var bx = cx;
          var by = cy;
          for (final (dx, dy) in dirs) {
            final nx = cx + dx;
            final ny = cy + dy;
            if (nx < 2 || nx >= w - 2 || ny < 2 || ny >= h - 2) continue;
            final nIdx = ny * w + nx;
            if (activeEdge[nIdx] != 0 && visited[nIdx] == 0) {
              final val = edgeStrength[nIdx];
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
          for (final (dx, dy) in dirs) {
            final sx = cx + dx;
            final sy = cy + dy;
            if (sx == bx && sy == by) continue;
            final sIdx = sy * w + sx;
            if (activeEdge[sIdx] != 0) visited[sIdx] = 1;
          }
          cx = bx;
          cy = by;
          score += bestVal;
          chain.add((cx + 0.5, cy + 0.5));
        }

        if (chain.length >= 6) {
          chains.add((score, chain));
        }
      }
    }

    chains.sort((a, b) => b.$1.compareTo(a.$1));
    final maxLines = (14 + (detail * 28).round()).clamp(14, 42);
    final result = <ExtractedDetailLine>[];

    for (final (_, rawChain) in chains.take(maxLines)) {
      final simp = _rdpOpen(rawChain, 1.35, w, h);
      if (simp.length < 2) continue;
      final flat = <double>[];
      for (final p in simp) {
        flat.add(_round4((p.$1 / w).clamp(0.0, 1.0)));
        flat.add(_round4((p.$2 / h).clamp(0.0, 1.0)));
      }
      result.add(ExtractedDetailLine(points: flat, strokeWidth: 1.7));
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
