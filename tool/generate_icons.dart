import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

void main() {
  _writeIcon('web/favicon.png', 64, maskable: false);
  _writeIcon('web/icons/Icon-192.png', 192, maskable: false);
  _writeIcon('web/icons/Icon-512.png', 512, maskable: false);
  _writeIcon('web/icons/Icon-maskable-192.png', 192, maskable: true);
  _writeIcon('web/icons/Icon-maskable-512.png', 512, maskable: true);
  stdout.writeln('Generated PlayBox PWA icons.');
}

void _writeIcon(String path, int size, {required bool maskable}) {
  final rgba = Uint8List(size * size * 4);
  final pad = maskable ? 0.14 : 0.04;
  final scale = 1.0 - pad * 2;

  for (var y = 0; y < size; y++) {
    for (var x = 0; x < size; x++) {
      // 2x2 supersampling for smooth edges
      double rAcc = 0, gAcc = 0, bAcc = 0, aAcc = 0;
      for (var sy = 0; sy < 2; sy++) {
        for (var sx = 0; sx < 2; sx++) {
          final u = (x + (sx + 0.5) * 0.5) / size;
          final v = (y + (sy + 0.5) * 0.5) / size;
          final c = _sample(u, v, maskable: maskable, pad: pad, scale: scale);
          rAcc += c.$1;
          gAcc += c.$2;
          bAcc += c.$3;
          aAcc += c.$4;
        }
      }
      final idx = (y * size + x) * 4;
      rgba[idx] = (rAcc * 0.25).round().clamp(0, 255);
      rgba[idx + 1] = (gAcc * 0.25).round().clamp(0, 255);
      rgba[idx + 2] = (bAcc * 0.25).round().clamp(0, 255);
      rgba[idx + 3] = (aAcc * 0.25).round().clamp(0, 255);
    }
  }

  final png = _encodePng(size, size, rgba);
  final file = File(path);
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(png);
}

(double, double, double, double) _sample(
  double u,
  double v, {
  required bool maskable,
  required double pad,
  required double scale,
}) {
  // Vibrant sunset coral-to-orange gradient background
  final t = (u * 0.45 + v * 0.55).clamp(0.0, 1.0);
  var r = _lerp(255, 255, t);
  var g = _lerp(107, 159, t);
  var b = _lerp(107, 67, t);
  var a = 255.0;

  if (!maskable) {
    final d = _sdRoundRect(u - 0.5, v - 0.5, 0.46, 0.46, 0.12);
    if (d > 0) return (0, 0, 0, 0);
  }

  // Subtle top highlight glow
  final glow = math.max(0.0, 1.0 - math.sqrt(math.pow(u - 0.28, 2) + math.pow(v - 0.22, 2)) * 1.6);
  r = (r + glow * 35).clamp(0, 255);
  g = (g + glow * 35).clamp(0, 255);
  b = (b + glow * 25).clamp(0, 255);

  // Transform into controller coordinate space [-0.5, 0.5]
  final cx = (u - 0.5) / scale;
  final cy = (v - 0.5) / scale;

  // Soft drop shadow under gamepad
  final shadowBody = _gamepadSdf(cx, cy - 0.04);
  if (shadowBody < 0.02) {
    final s = ((0.02 - shadowBody) / 0.04).clamp(0.0, 1.0) * 0.22;
    r *= (1 - s);
    g *= (1 - s);
    b *= (1 - s);
  }

  // Gamepad body (warm cream white)
  final body = _gamepadSdf(cx, cy);
  if (body <= 0) {
    r = 255;
    g = 251;
    b = 242;
    // Slight bottom shading
    if (cy > 0.08) {
      r = 244;
      g = 236;
      b = 222;
    }

    // D-pad on left (-0.17, 0.0)
    final dpadH = _sdRoundRect(cx + 0.17, cy, 0.085, 0.028, 0.012);
    final dpadV = _sdRoundRect(cx + 0.17, cy, 0.028, 0.085, 0.012);
    if (math.min(dpadH, dpadV) <= 0) {
      return (43, 45, 66, 255);
    }

    // Center mini start/select pills
    final pill1 = _sdRoundRect(cx - 0.025, cy + 0.03, 0.022, 0.010, 0.008);
    final pill2 = _sdRoundRect(cx + 0.025, cy + 0.03, 0.022, 0.010, 0.008);
    if (math.min(pill1, pill2) <= 0) {
      return (148, 163, 184, 255);
    }

    // Colorful ABXY buttons on right (+0.17, 0.0)
    if (_circle(cx, cy, 0.17, -0.055, 0.034)) return (255, 209, 102, 255); // Yellow
    if (_circle(cx, cy, 0.225, 0.0, 0.034)) return (239, 71, 111, 255); // Pink/Red
    if (_circle(cx, cy, 0.17, 0.055, 0.034)) return (6, 214, 160, 255); // Mint Green
    if (_circle(cx, cy, 0.115, 0.0, 0.034)) return (17, 138, 178, 255); // Sky Blue
  }

  // Sparkle star top-right
  final starD = _starSdf(cx - 0.28, cy + 0.26, 0.07);
  if (starD <= 0) {
    return (255, 234, 138, 255);
  }

  return (r, g, b, a);
}

bool _circle(double x, double y, double cx, double cy, double rad) {
  final dx = x - cx;
  final dy = y - cy;
  return dx * dx + dy * dy <= rad * rad;
}

double _gamepadSdf(double x, double y) {
  final mainBar = _sdRoundRect(x, y, 0.27, 0.14, 0.11);
  final leftGrip = _sdCircle(x + 0.21, y - 0.06, 0.145);
  final rightGrip = _sdCircle(x - 0.21, y - 0.06, 0.145);
  return math.min(mainBar, math.min(leftGrip, rightGrip));
}

double _starSdf(double x, double y, double r) {
  final ax = x.abs();
  final ay = y.abs();
  return (math.pow(ax, 0.65) + math.pow(ay, 0.65)).toDouble() - math.pow(r, 0.65).toDouble();
}

double _sdCircle(double x, double y, double r) => math.sqrt(x * x + y * y) - r;

double _sdRoundRect(double x, double y, double bx, double by, double r) {
  final qx = x.abs() - bx + r;
  final qy = y.abs() - by + r;
  final outside = math.sqrt(math.pow(math.max(qx, 0.0), 2) + math.pow(math.max(qy, 0.0), 2));
  final inside = math.min(math.max(qx, qy), 0.0);
  return outside + inside - r;
}

double _lerp(double a, double b, double t) => a + (b - a) * t;

Uint8List _encodePng(int width, int height, Uint8List rgba) {
  final raw = BytesBuilder(copy: false);
  for (var y = 0; y < height; y++) {
    raw.addByte(0); // filter type 0 (None)
    final rowStart = y * width * 4;
    raw.add(rgba.sublist(rowStart, rowStart + width * 4));
  }
  final compressed = zlib.encode(raw.toBytes());

  final out = BytesBuilder(copy: false);
  out.add([137, 80, 78, 71, 13, 10, 26, 10]); // PNG signature

  final ihdr = ByteData(13)
    ..setUint32(0, width)
    ..setUint32(4, height)
    ..setUint8(8, 8) // bit depth
    ..setUint8(9, 6) // color type RGBA
    ..setUint8(10, 0)
    ..setUint8(11, 0)
    ..setUint8(12, 0);
  _addChunk(out, 'IHDR', ihdr.buffer.asUint8List());
  _addChunk(out, 'IDAT', Uint8List.fromList(compressed));
  _addChunk(out, 'IEND', Uint8List(0));
  return out.toBytes();
}

void _addChunk(BytesBuilder out, String type, Uint8List data) {
  final len = ByteData(4)..setUint32(0, data.length);
  out.add(len.buffer.asUint8List());
  final typeBytes = Uint8List.fromList(type.codeUnits);
  out.add(typeBytes);
  out.add(data);
  final crcInput = BytesBuilder(copy: false)
    ..add(typeBytes)
    ..add(data);
  final crc = ByteData(4)..setUint32(0, _crc32(crcInput.toBytes()));
  out.add(crc.buffer.asUint8List());
}

int _crc32(Uint8List bytes) {
  var crc = 0xFFFFFFFF;
  for (final byte in bytes) {
    crc ^= byte;
    for (var i = 0; i < 8; i++) {
      if ((crc & 1) != 0) {
        crc = (crc >>> 1) ^ 0xEDB88320;
      } else {
        crc = crc >>> 1;
      }
    }
  }
  return crc ^ 0xFFFFFFFF;
}
