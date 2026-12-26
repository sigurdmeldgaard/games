// Builds the `package:ndarray` dart2wasm Web Worker and fetches pinned,
// SHA-256-verified self-hosted MediaPipe Vision Wasm + models for
// Prinsesse-malebog (100% offline-capable PWA, zero runtime CDN calls).
//
// Usage:
//   dart run tool/build_photo_worker.dart
//
// Produces (under web/photo_worker/, gitignored):
//   - native_math.wasm
//   - ndarray_wasm_loader.mjs
//   - photo_worker.wasm / photo_worker.mjs
//   - mediapipe/vision_bundle.mjs
//   - mediapipe/wasm/vision_wasm_internal.{js,wasm}
//   - mediapipe/models/{selfie_multiclass_256x256.tflite,face_landmarker.task,pose_landmarker_lite.task}

import 'dart:convert';
import 'dart:io';

const _artifactTag = 'artifacts-v0.4.0';
const _nativeMathUrl =
    'https://github.com/google/scientific_dart/releases/download/'
    '$_artifactTag/native_math-wasm32-wasi.wasm';
const _nativeMathSha256 =
    'f33f3e1c0ec953a628ef2d08be78f51e45dc72f3beee6b3a94ae20986d3b9b1b';

const _mpTasksVersion = '1.5.0';
const _mpTasksUrl =
    'https://registry.npmjs.org/@mediapipe/tasks-vision/-/tasks-vision-$_mpTasksVersion.tgz';
const _mpTasksSha256 =
    'a7c5ae711487d0d68b30d8d725d8fd468f89b3573a80d37d22879cab57db1350';

const _mpModels = <({String name, String url, String sha256})>[
  (
    name: 'selfie_multiclass_256x256.tflite',
    url:
        'https://storage.googleapis.com/mediapipe-models/image_segmenter/selfie_multiclass_256x256/float32/latest/selfie_multiclass_256x256.tflite',
    sha256:
        'c6748b1253a99067ef71f7e26ca71096cd449baefa8f101900ea23016507e0e0',
  ),
  (
    name: 'face_landmarker.task',
    url:
        'https://storage.googleapis.com/mediapipe-models/face_landmarker/face_landmarker/float16/latest/face_landmarker.task',
    sha256:
        '64184e229b263107bc2b804c6625db1341ff2bb731874b0bcc2fe6544e0bc9ff',
  ),
  (
    name: 'pose_landmarker_lite.task',
    url:
        'https://storage.googleapis.com/mediapipe-models/pose_landmarker/pose_landmarker_lite/float16/latest/pose_landmarker_lite.task',
    sha256:
        '59929e1d1ee95287735ddd833b19cf4ac46d29bc7afddbbf6753c459690d574a',
  ),
];

Future<void> main(List<String> args) async {
  final root = Directory.current;
  final workerPkgDir = Directory('${root.path}/packages/photo_coloring_worker');
  final cacheDir = Directory('${root.path}/.dart_tool/photo_worker')
    ..createSync(recursive: true);
  final outDir = Directory('${root.path}/web/photo_worker')
    ..createSync(recursive: true);

  if (!workerPkgDir.existsSync()) {
    stderr.writeln('Run from repository root (missing packages/photo_coloring_worker).');
    exit(2);
  }

  final dartExe = Platform.resolvedExecutable;

  // 1. Ensure worker dependencies are resolved.
  final pkgConfigFile = File('${workerPkgDir.path}/.dart_tool/package_config.json');
  if (!pkgConfigFile.existsSync() || args.contains('--pub-get')) {
    stdout.writeln('[photo_worker] Running dart pub get...');
    await _runChecked(
      dartExe,
      ['pub', 'get'],
      workingDirectory: workerPkgDir.path,
    );
  }

  // 2. Generate Wasm-compatible package:ffi overlay & package_config.json.
  stdout.writeln('[photo_worker] Preparing Wasm package:ffi overlay...');
  final resolved = _prepareWasmPackageConfig(pkgConfigFile, cacheDir);

  // 3. Copy ndarray_wasm_loader.mjs from resolved package:ndarray.
  final loaderSrc = File('${resolved.ndarrayRoot.path}/web/ndarray_wasm_loader.mjs');
  if (!loaderSrc.existsSync()) {
    throw StateError('Missing ${loaderSrc.path} in resolved package:ndarray.');
  }
  loaderSrc.copySync('${outDir.path}/ndarray_wasm_loader.mjs');

  // 4. Download & SHA-256 verify prebuilt native_math-wasm32-wasi.wasm (cached).
  final cachedNativeWasm = File('${cacheDir.path}/native_math-$_artifactTag.wasm');
  await _ensureVerifiedFile(
    cachedNativeWasm,
    url: _nativeMathUrl,
    expectedSha256: _nativeMathSha256,
    label: 'native_math.wasm ($_artifactTag)',
  );
  cachedNativeWasm.copySync('${outDir.path}/native_math.wasm');

  // 5. Download & verify self-hosted MediaPipe Vision Wasm + 3 models (cached).
  await _ensureMediaPipeAssets(cacheDir, outDir);

  // 6. Compile worker_main.dart -> web/photo_worker/photo_worker.wasm (+ .mjs).
  final workerEntry = '${workerPkgDir.path}/web/worker_main.dart';
  final wasmOut = '${outDir.path}/photo_worker.wasm';
  stdout.writeln('[photo_worker] Compiling $workerEntry -> $wasmOut...');
  await _runChecked(
    dartExe,
    [
      'compile',
      'wasm',
      '--packages=${resolved.wasmPackageConfig.path}',
      '--extra-compiler-option=--enable-experimental-ffi',
      '-O2',
      workerEntry,
      '-o',
      wasmOut,
    ],
    workingDirectory: workerPkgDir.path,
  );

  final wasmSizeKb = (File(wasmOut).lengthSync() / 1024).toStringAsFixed(1);
  final nativeSizeMb =
      (File('${outDir.path}/native_math.wasm').lengthSync() / (1024 * 1024))
          .toStringAsFixed(2);
  stdout.writeln(
    '[photo_worker] Ready: photo_worker.wasm ($wasmSizeKb KB) + '
    'native_math.wasm ($nativeSizeMb MB) + MediaPipe Vision $_mpTasksVersion',
  );
}

Future<void> _ensureMediaPipeAssets(Directory cacheDir, Directory outDir) async {
  final mpCache = Directory('${cacheDir.path}/mediapipe')
    ..createSync(recursive: true);
  final mpOut = Directory('${outDir.path}/mediapipe')
    ..createSync(recursive: true);
  final mpWasmOut = Directory('${mpOut.path}/wasm')
    ..createSync(recursive: true);
  final mpModelsOut = Directory('${mpOut.path}/models')
    ..createSync(recursive: true);

  final tgzFile = File('${mpCache.path}/tasks-vision-$_mpTasksVersion.tgz');
  await _ensureVerifiedFile(
    tgzFile,
    url: _mpTasksUrl,
    expectedSha256: _mpTasksSha256,
    label: '@mediapipe/tasks-vision $_mpTasksVersion',
  );

  // Extract only the exact vision runtime files needed for browser inference.
  final extractDir = Directory('${mpCache.path}/extracted-$_mpTasksVersion');
  final bundleFile = File('${extractDir.path}/package/vision_bundle.mjs');
  if (!bundleFile.existsSync()) {
    extractDir.createSync(recursive: true);
    await _runChecked('tar', [
      '-xzf',
      tgzFile.path,
      '-C',
      extractDir.path,
      'package/vision_bundle.mjs',
      'package/wasm/vision_wasm_internal.js',
      'package/wasm/vision_wasm_internal.wasm',
    ]);
  }
  File('${extractDir.path}/package/vision_bundle.mjs')
      .copySync('${mpOut.path}/vision_bundle.mjs');
  File('${extractDir.path}/package/wasm/vision_wasm_internal.js')
      .copySync('${mpWasmOut.path}/vision_wasm_internal.js');
  File('${extractDir.path}/package/wasm/vision_wasm_internal.wasm')
      .copySync('${mpWasmOut.path}/vision_wasm_internal.wasm');

  for (final model in _mpModels) {
    final cached = File('${mpCache.path}/${model.name}');
    await _ensureVerifiedFile(
      cached,
      url: model.url,
      expectedSha256: model.sha256,
      label: model.name,
    );
    cached.copySync('${mpModelsOut.path}/${model.name}');
  }
}

Future<void> _ensureVerifiedFile(
  File target, {
  required String url,
  required String expectedSha256,
  required String label,
}) async {
  if (target.existsSync()) {
    final hash = await _sha256File(target);
    if (hash == expectedSha256) {
      stdout.writeln('[photo_worker] Using cached $label (SHA-256 OK).');
      return;
    }
    stdout.writeln('[photo_worker] Cached $label hash mismatch; re-downloading...');
    target.deleteSync();
  }

  stdout.writeln('[photo_worker] Downloading $label...');
  final tmp = File('${target.path}.tmp');
  final client = HttpClient();
  try {
    final request = await client.getUrl(Uri.parse(url));
    request.followRedirects = true;
    final response = await request.close();
    if (response.statusCode != 200) {
      throw StateError('Failed to download $url: HTTP ${response.statusCode}');
    }
    final sink = tmp.openWrite();
    await response.pipe(sink);
  } finally {
    client.close();
  }

  final hash = await _sha256File(tmp);
  if (hash != expectedSha256) {
    tmp.deleteSync();
    throw StateError(
      'SHA-256 mismatch for $label!\n'
      '  Expected: $expectedSha256\n'
      '  Actual:   $hash',
    );
  }
  tmp.renameSync(target.path);
  stdout.writeln('[photo_worker] Verified $label SHA-256.');
}

Future<String> _sha256File(File file) async {
  for (final cmd in [
    ('sha256sum', [file.path]),
    ('shasum', ['-a', '256', file.path]),
  ]) {
    try {
      final res = await Process.run(cmd.$1, cmd.$2);
      if (res.exitCode == 0) {
        final out = (res.stdout as String).trim();
        final token = out.split(RegExp(r'\s+')).first.toLowerCase();
        if (token.length == 64) return token;
      }
    } catch (_) {}
  }
  throw StateError('Neither sha256sum nor shasum found to verify ${file.path}.');
}

({Directory ndarrayRoot, File wasmPackageConfig}) _prepareWasmPackageConfig(
  File hostPackageConfigFile,
  Directory cacheDir,
) {
  final decoded =
      jsonDecode(hostPackageConfigFile.readAsStringSync()) as Map<String, Object?>;
  final rawPackages = decoded['packages']! as List<Object?>;
  final baseUri = hostPackageConfigFile.uri;

  final wasmFfiDir = Directory('${cacheDir.path}/wasm_ffi_pkg');
  final wasmFfiSrcDir = Directory('${wasmFfiDir.path}/lib/src')
    ..createSync(recursive: true);

  Directory? hostFfiRoot;
  Directory? ndarrayRoot;

  for (final raw in rawPackages) {
    final pkg = raw! as Map<String, Object?>;
    final rawRootUri = pkg['rootUri'] as String?;
    if (rawRootUri == null) continue;
    final resolvedUri = baseUri.resolve(rawRootUri);
    pkg['rootUri'] = resolvedUri.toString();

    final name = pkg['name'] as String?;
    if (name == 'ffi') {
      hostFfiRoot = Directory.fromUri(resolvedUri);
      pkg['rootUri'] = wasmFfiDir.uri.toString();
    } else if (name == 'ndarray') {
      ndarrayRoot = Directory.fromUri(resolvedUri);
    }
  }

  if (hostFfiRoot == null || !hostFfiRoot.existsSync()) {
    throw StateError('package:ffi not resolved in ${hostPackageConfigFile.path}.');
  }
  if (ndarrayRoot == null || !ndarrayRoot.existsSync()) {
    throw StateError('package:ndarray not resolved in ${hostPackageConfigFile.path}.');
  }

  for (final rel in ['pubspec.yaml', 'lib/ffi.dart', 'lib/src/arena.dart']) {
    final src = File('${hostFfiRoot.path}/$rel');
    if (src.existsSync()) {
      final dst = File('${wasmFfiDir.path}/$rel')
        ..parent.createSync(recursive: true);
      src.copySync(dst.path);
    }
  }

  File('${wasmFfiSrcDir.path}/allocation.dart').writeAsStringSync(_wasmAllocationDart);
  File('${wasmFfiSrcDir.path}/utf8.dart').writeAsStringSync(_wasmUtf8Dart);
  File('${wasmFfiSrcDir.path}/utf16.dart').writeAsStringSync(_wasmUtf16Dart);

  final outConfig = File('${cacheDir.path}/wasm_package_config.json');
  outConfig.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(decoded));

  return (ndarrayRoot: ndarrayRoot, wasmPackageConfig: outConfig);
}

Future<void> _runChecked(
  String executable,
  List<String> args, {
  String? workingDirectory,
}) async {
  final proc = await Process.start(
    executable,
    args,
    workingDirectory: workingDirectory,
    mode: ProcessStartMode.inheritStdio,
  );
  final code = await proc.exitCode;
  if (code != 0) {
    throw ProcessException(executable, args, 'Exited with code $code', code);
  }
}

// Wasm32-compatible package:ffi overlay (avoids dart:io and Pointer.asTypedList
// when compiled with dart2wasm --enable-experimental-ffi).
const _wasmAllocationDart = r'''
import 'dart:ffi';
import 'dart:io';

const bool _isWasm = bool.fromEnvironment('dart.tool.dart2wasm');
bool get _isWindows => !_isWasm && Platform.isWindows;

typedef PosixMallocNative = Pointer Function(IntPtr);

@Native<PosixMallocNative>(symbol: 'malloc')
external Pointer posixMalloc(int size);

typedef PosixCallocNative = Pointer Function(IntPtr num, IntPtr size);

@Native<PosixCallocNative>(symbol: 'calloc')
external Pointer posixCalloc(int num, int size);

typedef PosixFreeNative = Void Function(Pointer);

@Native<Void Function(Pointer)>(symbol: 'free')
external void posixFree(Pointer ptr);

final Pointer<NativeFunction<PosixFreeNative>> posixFreePointer =
    Native.addressOf(posixFree);

final DynamicLibrary ole32lib = DynamicLibrary.open('ole32.dll');

typedef WinCoTaskMemAllocNative = Pointer Function(Size);
typedef WinCoTaskMemAlloc = Pointer Function(int);
final WinCoTaskMemAlloc winCoTaskMemAlloc = ole32lib
    .lookupFunction<WinCoTaskMemAllocNative, WinCoTaskMemAlloc>(
      'CoTaskMemAlloc',
    );

typedef WinCoTaskMemFreeNative = Void Function(Pointer);
typedef WinCoTaskMemFree = void Function(Pointer);
final Pointer<NativeFunction<WinCoTaskMemFreeNative>> winCoTaskMemFreePointer =
    ole32lib.lookup('CoTaskMemFree');
final WinCoTaskMemFree winCoTaskMemFree = winCoTaskMemFreePointer.asFunction();

final class MallocAllocator implements Allocator {
  const MallocAllocator._();

  @override
  Pointer<T> allocate<T extends NativeType>(int byteCount, {int? alignment}) {
    if (byteCount < 0 || (_isWasm && byteCount > 0x7fffffff)) {
      throw ArgumentError('Could not allocate $byteCount bytes.');
    }
    Pointer<T> result;
    if (_isWindows) {
      result = winCoTaskMemAlloc(byteCount).cast();
    } else {
      result = posixMalloc(byteCount).cast();
    }
    if (result.address == 0) {
      throw ArgumentError('Could not allocate $byteCount bytes.');
    }
    return result;
  }

  @override
  void free(Pointer pointer) {
    if (_isWindows) {
      winCoTaskMemFree(pointer);
    } else {
      posixFree(pointer);
    }
  }

  Pointer<NativeFinalizerFunction> get nativeFree =>
      _isWindows ? winCoTaskMemFreePointer : posixFreePointer;
}

const MallocAllocator malloc = MallocAllocator._();

final class CallocAllocator implements Allocator {
  const CallocAllocator._();

  void _zeroMemory(Pointer destination, int length) {
    final ptr = destination.cast<Uint8>();
    for (var i = 0; i < length; i++) {
      ptr[i] = 0;
    }
  }

  @override
  Pointer<T> allocate<T extends NativeType>(int byteCount, {int? alignment}) {
    if (byteCount < 0 || (_isWasm && byteCount > 0x7fffffff)) {
      throw ArgumentError('Could not allocate $byteCount bytes.');
    }
    Pointer<T> result;
    if (_isWindows) {
      result = winCoTaskMemAlloc(byteCount).cast();
    } else {
      result = posixCalloc(byteCount, 1).cast();
    }
    if (result.address == 0) {
      throw ArgumentError('Could not allocate $byteCount bytes.');
    }
    if (_isWindows) {
      _zeroMemory(result, byteCount);
    }
    return result;
  }

  @override
  void free(Pointer pointer) {
    if (_isWindows) {
      winCoTaskMemFree(pointer);
    } else {
      posixFree(pointer);
    }
  }

  Pointer<NativeFinalizerFunction> get nativeFree =>
      _isWindows ? winCoTaskMemFreePointer : posixFreePointer;
}

const CallocAllocator calloc = CallocAllocator._();
''';

const _wasmUtf8Dart = r'''
import 'dart:convert';
import 'dart:ffi';
import 'dart:typed_data';

import '../ffi.dart';

const bool _isWasm = bool.fromEnvironment('dart.tool.dart2wasm');

final class Utf8 extends Opaque {}

extension Utf8Pointer on Pointer<Utf8> {
  int get length {
    _ensureNotNullptr('length');
    return _length(cast<Uint8>());
  }

  String toDartString({int? length}) {
    _ensureNotNullptr('toDartString');
    final codeUnits = cast<Uint8>();
    if (length != null) {
      RangeError.checkNotNegative(length, 'length');
    } else {
      length = _length(codeUnits);
    }
    if (_isWasm) {
      final bytes = Uint8List(length);
      for (var i = 0; i < length; i++) {
        bytes[i] = codeUnits[i];
      }
      return utf8.decode(bytes);
    }
    return utf8.decode(codeUnits.asTypedList(length));
  }

  static int _length(Pointer<Uint8> codeUnits) {
    var length = 0;
    while (codeUnits[length] != 0) {
      length++;
    }
    return length;
  }

  void _ensureNotNullptr(String operation) {
    if (this == nullptr) {
      throw UnsupportedError(
        "Operation '$operation' not allowed on a 'nullptr'.",
      );
    }
  }
}

extension StringUtf8Pointer on String {
  Pointer<Utf8> toNativeUtf8({Allocator allocator = malloc}) {
    final units = utf8.encode(this);
    final result = allocator<Uint8>(units.length + 1);
    if (_isWasm) {
      for (var i = 0; i < units.length; i++) {
        result[i] = units[i];
      }
      result[units.length] = 0;
    } else {
      final nativeString = result.asTypedList(units.length + 1);
      nativeString.setAll(0, units);
      nativeString[units.length] = 0;
    }
    return result.cast();
  }
}
''';

const _wasmUtf16Dart = r'''
import 'dart:ffi';
import 'dart:typed_data';

import '../ffi.dart';

const bool _isWasm = bool.fromEnvironment('dart.tool.dart2wasm');

final class Utf16 extends Opaque {}

extension Utf16Pointer on Pointer<Utf16> {
  int get length {
    _ensureNotNullptr('length');
    return _length(cast<Uint16>());
  }

  String toDartString({int? length}) {
    _ensureNotNullptr('toDartString');
    final codeUnits = cast<Uint16>();
    if (length == null) {
      final buffer = StringBuffer();
      var i = 0;
      while (true) {
        final char = (codeUnits + i).value;
        if (char == 0) return buffer.toString();
        buffer.writeCharCode(char);
        i++;
      }
    }
    RangeError.checkNotNegative(length, 'length');
    if (_isWasm) {
      final units = Uint16List(length);
      for (var i = 0; i < length; i++) {
        units[i] = codeUnits[i];
      }
      return String.fromCharCodes(units);
    }
    return String.fromCharCodes(codeUnits.asTypedList(length));
  }

  static int _length(Pointer<Uint16> codeUnits) {
    var length = 0;
    while (codeUnits[length] != 0) {
      length++;
    }
    return length;
  }

  void _ensureNotNullptr(String operation) {
    if (this == nullptr) {
      throw UnsupportedError(
        "Operation '$operation' not allowed on a 'nullptr'.",
      );
    }
  }
}

extension StringUtf16Pointer on String {
  Pointer<Utf16> toNativeUtf16({Allocator allocator = malloc}) {
    final units = codeUnits;
    final result = allocator<Uint16>(units.length + 1);
    if (_isWasm) {
      for (var i = 0; i < units.length; i++) {
        result[i] = units[i];
      }
      result[units.length] = 0;
    } else {
      final nativeString = result.asTypedList(units.length + 1);
      nativeString.setRange(0, units.length, units);
      nativeString[units.length] = 0;
    }
    return result.cast();
  }
}
''';
