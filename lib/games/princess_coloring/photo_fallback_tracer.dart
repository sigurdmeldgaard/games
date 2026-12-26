import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';

import 'custom_photo_template.dart';

/// Lightweight pure-Dart fallback tracer used only in headless tests or
/// browsers without WasmGC Web Worker support. On modern browsers, the
/// `package:ndarray` dart2wasm Web Worker (`photo_worker/worker.mjs`) handles
/// guided filtering, Sobel/DoG edges, and `cdist` k-means off the UI thread.
PhotoTraceResult tracePhotoFallback(
  Uint8List rgba,
  int width,
  int height, {
  double detail = 0.45,
  bool includeInnerLines = true,
}) {
  final n = width * height;
  if (width < 8 || height < 8 || rgba.length < n * 4) {
    return const PhotoTraceResult(
      regions: [
        PhotoPolygonRegion(
          id: 'photo_r_0',
          points: [0, 0, 1, 0, 1, 1, 0, 1],
          pixelArea: 64,
        ),
      ],
      details: [],
      engine: 'fallback',
    );
  }

  final d = detail.clamp(0.0, 1.0);
  final k = (5 + (d * 4).round()).clamp(5, 9);

  // Quick box-blur smoothing (radius 2)
  final r = Float32List(n);
  final g = Float32List(n);
  final b = Float32List(n);
  const inv255 = 1.0 / 255.0;
  for (var i = 0; i < n; i++) {
    final o = i * 4;
    r[i] = rgba[o] * inv255;
    g[i] = rgba[o + 1] * inv255;
    b[i] = rgba[o + 2] * inv255;
  }

  final rS = _boxBlur(r, width, height, 2);
  final gS = _boxBlur(g, width, height, 2);
  final bS = _boxBlur(b, width, height, 2);

  // Quantize by luminance + chroma buckets
  final labels = Int32List(n);
  for (var i = 0; i < n; i++) {
    final lum = 0.299 * rS[i] + 0.587 * gS[i] + 0.114 * bS[i];
    final lBucket = (lum * (k - 1)).round().clamp(0, k - 1);
    final hueBias = (rS[i] - bS[i]).abs() > 0.22
        ? (rS[i] > bS[i] ? 1 : 2)
        : 0;
    labels[i] = lBucket * 3 + hueBias;
  }

  // Connected components
  final compGrid = Int32List(n)..fillRange(0, n, -1);
  final queue = Int32List(n);
  final areas = <int>[];
  var nextId = 0;
  for (var start = 0; start < n; start++) {
    if (compGrid[start] != -1) continue;
    final target = labels[start];
    final id = nextId++;
    compGrid[start] = id;
    var qh = 0;
    var qt = 0;
    queue[qt++] = start;
    var count = 0;
    while (qh < qt) {
      final idx = queue[qh++];
      count++;
      final x = idx % width;
      final y = idx ~/ width;
      if (x > 0 && compGrid[idx - 1] == -1 && labels[idx - 1] == target) {
        compGrid[idx - 1] = id;
        queue[qt++] = idx - 1;
      }
      if (x + 1 < width && compGrid[idx + 1] == -1 && labels[idx + 1] == target) {
        compGrid[idx + 1] = id;
        queue[qt++] = idx + 1;
      }
      if (y > 0 && compGrid[idx - width] == -1 && labels[idx - width] == target) {
        compGrid[idx - width] = id;
        queue[qt++] = idx - width;
      }
      if (y + 1 < height && compGrid[idx + width] == -1 && labels[idx + width] == target) {
        compGrid[idx + width] = id;
        queue[qt++] = idx + width;
      }
    }
    areas.add(count);
  }

  final minArea = (n * (0.012 - d * 0.008)).round().clamp(24, 400);
  final order = List<int>.generate(nextId, (i) => i)
    ..sort((a, b) => areas[b].compareTo(areas[a]));

  final maxRegions = (14 + (d * 28).round()).clamp(14, 42);
  final regions = <PhotoPolygonRegion>[];
  var regNum = 0;
  for (final id in order) {
    if (areas[id] < minArea || regions.length >= maxRegions) break;
    final rawLoops = _traceAllLoops(compGrid, width, height, id);
    if (rawLoops.isEmpty) continue;
    final encoded = <List<double>>[];
    for (final loop in rawLoops) {
      if (loop.length < 3) continue;
      final pts = <double>[];
      final step = math.max(1, loop.length ~/ 48);
      for (var i = 0; i < loop.length; i += step) {
        pts.add((loop[i].$1 / width * 10000).round() / 10000.0);
        pts.add((loop[i].$2 / height * 10000).round() / 10000.0);
      }
      if (pts.length >= 6) encoded.add(pts);
    }
    if (encoded.isNotEmpty) {
      regions.add(
        PhotoPolygonRegion(
          id: 'photo_r_${regNum++}',
          loops: encoded,
          pixelArea: areas[id],
        ),
      );
    }
  }

  if (regions.isEmpty) {
    regions.add(
      PhotoPolygonRegion(
        id: 'photo_r_0',
        points: const [0, 0, 1, 0, 1, 1, 0, 1],
        pixelArea: n,
      ),
    );
  }

  return PhotoTraceResult(
    regions: regions,
    details: const [],
    engine: 'fallback',
  );
}

Float32List _boxBlur(Float32List src, int w, int h, int radius) {
  final out = Float32List(src.length);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      var sum = 0.0;
      var cnt = 0;
      for (var dy = -radius; dy <= radius; dy++) {
        final ny = (y + dy).clamp(0, h - 1);
        final row = ny * w;
        for (var dx = -radius; dx <= radius; dx++) {
          final nx = (x + dx).clamp(0, w - 1);
          sum += src[row + nx];
          cnt++;
        }
      }
      out[y * w + x] = sum / cnt;
    }
  }
  return out;
}

List<List<(double, double)>> _traceAllLoops(Int32List grid, int w, int h, int id) {
  final stride = w + 1;
  final outgoing = HashMap<int, List<int>>();
  void addEdge(int x0, int y0, int x1, int y1) {
    (outgoing[y0 * stride + x0] ??= <int>[]).add(y1 * stride + x1);
  }

  for (var y = 0; y < h; y++) {
    final row = y * w;
    for (var x = 0; x < w; x++) {
      if (grid[row + x] != id) continue;
      if (y == 0 || grid[row - w + x] != id) addEdge(x, y, x + 1, y);
      if (x + 1 == w || grid[row + x + 1] != id) addEdge(x + 1, y, x + 1, y + 1);
      if (y + 1 == h || grid[row + w + x] != id) addEdge(x + 1, y + 1, x, y + 1);
      if (x == 0 || grid[row + x - 1] != id) addEdge(x, y + 1, x, y);
    }
  }

  final loops = <List<(double, double)>>[];
  while (outgoing.isNotEmpty) {
    final start = outgoing.keys.first;
    final list = outgoing[start]!;
    var cur = list.removeLast();
    if (list.isEmpty) outgoing.remove(start);
    final pts = <(double, double)>[
      ((start % stride).toDouble(), (start ~/ stride).toDouble()),
    ];
    var guard = 0;
    while (cur != start && guard++ < (w + 1) * (h + 1) * 4) {
      pts.add(((cur % stride).toDouble(), (cur ~/ stride).toDouble()));
      final nexts = outgoing[cur];
      if (nexts == null || nexts.isEmpty) break;
      final nxt = nexts.removeLast();
      if (nexts.isEmpty) outgoing.remove(cur);
      cur = nxt;
    }
    if (pts.length >= 4) loops.add(pts);
  }
  loops.sort((a, b) => b.length.compareTo(a.length));
  return loops;
}
