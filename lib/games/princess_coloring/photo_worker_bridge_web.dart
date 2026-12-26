import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'custom_photo_template.dart';
import 'photo_fallback_tracer.dart';
import 'photo_worker_bridge.dart';

bool get supportsPhotoCapture => true;

web.Worker? _worker;
bool _workerBroken = false;
int _nextRequestId = 1;
final Map<int, Completer<JSObject>> _pending = {};

Future<JSObject?>? _mediaPipeLoadFuture;
web.HTMLInputElement? _activeFileInput;
Completer<web.File?>? _activeFileCompleter;

Future<JSObject?> _ensureMediaPipeHelper() {
  final existing = globalContext.getProperty<JSObject?>('__spillekassenPhotoAI'.toJS);
  if (existing != null) return Future.value(existing);
  return _mediaPipeLoadFuture ??= _loadMediaPipeScript().then((obj) {
    if (obj == null) _mediaPipeLoadFuture = null;
    return obj;
  });
}

Future<JSObject?> _loadMediaPipeScript() async {
  try {
    final completer = Completer<JSObject?>();
    final helperUrl = web.URL(
      'photo_worker/mediapipe_helper.mjs',
      web.document.baseURI,
    ).href;
    final script = web.document.createElement('script') as web.HTMLScriptElement;
    script.type = 'module';
    script.src = helperUrl;
    script.onload = ((web.Event _) {
      if (!completer.isCompleted) {
        completer.complete(
          globalContext.getProperty<JSObject?>('__spillekassenPhotoAI'.toJS),
        );
      }
    }).toJS;
    script.onerror = ((web.Event _) {
      if (!completer.isCompleted) completer.complete(null);
    }).toJS;
    web.document.head?.appendChild(script);
    return await completer.future.timeout(
      const Duration(seconds: 15),
      onTimeout: () => null,
    );
  } catch (_) {
    return null;
  }
}

web.Worker? _ensureWorker() {
  if (_workerBroken) return null;
  if (_worker != null) return _worker;
  try {
    final workerUrl = web.URL(
      'photo_worker/worker.mjs',
      web.document.baseURI,
    ).href;
    final worker = web.Worker(
      workerUrl.toJS,
      web.WorkerOptions(type: 'module'),
    );
    worker.onmessage = ((web.MessageEvent event) {
      final data = event.data;
      if (data == null || !data.isA<JSObject>()) return;
      final obj = data as JSObject;
      final rawId = obj.getProperty<JSNumber?>('id'.toJS);
      if (rawId == null) return;
      final id = rawId.toDartInt;
      final completer = _pending.remove(id);
      completer?.complete(obj);
    }).toJS;
    worker.onerror = ((web.Event err) {
      _workerBroken = true;
      _worker = null;
      for (final c in _pending.values) {
        if (!c.isCompleted) {
          c.completeError(StateError('Photo worker error'));
        }
      }
      _pending.clear();
    }).toJS;
    _worker = worker;
    return worker;
  } catch (_) {
    _workerBroken = true;
    return null;
  }
}

Future<bool> warmupWorker() async {
  // Warm up MediaPipe models and the ndarray Wasm worker in parallel!
  unawaited(() async {
    try {
      final helper = await _ensureMediaPipeHelper();
      if (helper != null) {
        final promise =
            helper.callMethod<JSPromise<JSAny?>>('warmupMediaPipe'.toJS);
        await promise.toDart;
      }
    } catch (_) {}
  }());

  final worker = _ensureWorker();
  if (worker == null) return false;
  final id = _nextRequestId++;
  final completer = Completer<JSObject>();
  _pending[id] = completer;

  final msg = JSObject();
  msg.setProperty('id'.toJS, id.toJS);
  msg.setProperty('type'.toJS, 'warmup'.toJS);
  worker.postMessage(msg);

  try {
    final resp = await completer.future.timeout(const Duration(seconds: 25));
    final ok = resp.getProperty<JSBoolean?>('ok'.toJS)?.toDart ?? false;
    if (!ok) _workerBroken = true;
    return ok;
  } catch (_) {
    _pending.remove(id);
    _workerBroken = true;
    return false;
  }
}

Future<CapturedPhoto?> pickAndDecodePhoto({
  required bool preferCamera,
  int targetSize = 360,
  void Function()? onFileSelected,
}) async {
  // Clean up any stale pending picker (e.g. if user dismissed a previous OS
  // sheet on a browser that didn't fire `cancel`) without ever racing a real
  // file selection via a short window-focus timer!
  if (_activeFileCompleter != null && !_activeFileCompleter!.isCompleted) {
    _activeFileCompleter!.complete(null);
  }
  _activeFileInput?.remove();
  _activeFileInput = null;
  _activeFileCompleter = null;

  final input = web.document.createElement('input') as web.HTMLInputElement;
  input.type = 'file';
  input.accept = 'image/*';
  if (preferCamera) {
    input.setAttribute('capture', 'environment');
  }
  // Keep off-screen rather than display:none for best iOS/Android compatibility.
  input.style.position = 'fixed';
  input.style.left = '-9999px';
  input.style.top = '0';
  input.style.opacity = '0';
  input.style.width = '1px';
  input.style.height = '1px';
  web.document.body?.appendChild(input);

  final fileCompleter = Completer<web.File?>();
  _activeFileInput = input;
  _activeFileCompleter = fileCompleter;

  void finish(web.File? f) {
    if (_activeFileInput == input) {
      _activeFileInput = null;
      _activeFileCompleter = null;
    }
    if (!fileCompleter.isCompleted) {
      fileCompleter.complete(f);
    }
    input.remove();
  }

  input.addEventListener(
    'change',
    ((web.Event _) {
      final files = input.files;
      finish(files != null && files.length > 0 ? files.item(0) : null);
    }).toJS,
  );
  input.addEventListener(
    'cancel',
    ((web.Event _) => finish(null)).toJS,
  );

  input.click();

  final file = await fileCompleter.future;
  if (file == null) return null;

  // Notify UI immediately so a loading indicator appears while MediaPipe
  // downloads/warms up or analyzes the chosen photo.
  onFileSelected?.call();

  // Prefer the MediaPipe Vision helper (auto-centers person + 6-class mask +
  // 478 face landmarks + 33 pose landmarks).
  try {
    final helper = await _ensureMediaPipeHelper();
    if (helper != null) {
      final promise = helper.callMethod<JSPromise<JSObject?>>(
        'analyzePhotoFile'.toJS,
        file,
        targetSize.toJS,
      );
      final res = await promise.toDart.timeout(const Duration(seconds: 60));
      if (res != null) {
        final rgbaJs = res.getProperty<JSUint8Array?>('rgba'.toJS);
        final w = res.getProperty<JSNumber?>('width'.toJS)?.toDartInt ?? targetSize;
        final h = res.getProperty<JSNumber?>('height'.toJS)?.toDartInt ?? targetSize;
        if (rgbaJs != null) {
          final maskJs = res.getProperty<JSUint8Array?>('semanticMask'.toJS);
          final faceJson = res.getProperty<JSString?>('faceDataJson'.toJS)?.toDart;
          final poseJson = res.getProperty<JSString?>('poseDataJson'.toJS)?.toDart;
          final title = res.getProperty<JSString?>('suggestedTitle'.toJS)?.toDart;

          StorybookFaceData? faceData;
          if (faceJson != null && faceJson.isNotEmpty) {
            try {
              faceData = StorybookFaceData.fromJson(jsonDecode(faceJson));
            } catch (_) {}
          }
          PoseAnchors? poseAnchors;
          if (poseJson != null && poseJson.isNotEmpty) {
            try {
              poseAnchors = PoseAnchors.fromJson(jsonDecode(poseJson));
            } catch (_) {}
          }

          return CapturedPhoto(
            rgba: rgbaJs.toDart,
            width: w,
            height: h,
            suggestedTitle: title,
            semanticMask: maskJs?.toDart,
            faceData: faceData,
            poseAnchors: poseAnchors,
          );
        }
      }
    }
  } catch (_) {
    // Fall back cleanly to plain canvas decoding below.
  }

  return _decodeFileToSquareRgba(file, targetSize: targetSize);
}

Future<CapturedPhoto?> _decodeFileToSquareRgba(
  web.File file, {
  required int targetSize,
}) async {
  final canvas = web.document.createElement('canvas') as web.HTMLCanvasElement;
  canvas.width = targetSize;
  canvas.height = targetSize;
  final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D?;
  if (ctx == null) return null;

  try {
    final bitmap = await web.window.createImageBitmap(file).toDart;
    final sw = bitmap.width;
    final sh = bitmap.height;
    final side = math.min(sw, sh);
    final sx = (sw - side) * 0.5;
    final sy = sh > sw ? (sh - side) * 0.10 : (sh - side) * 0.5;
    ctx.drawImage(bitmap, sx, sy, side, side, 0, 0, targetSize, targetSize);
    bitmap.close();
  } catch (_) {
    final url = web.URL.createObjectURL(file);
    try {
      final img = web.HTMLImageElement();
      final loaded = Completer<bool>();
      img.onload = ((web.Event _) {
        if (!loaded.isCompleted) loaded.complete(true);
      }).toJS;
      img.onerror = ((web.Event _) {
        if (!loaded.isCompleted) loaded.complete(false);
      }).toJS;
      img.src = url;
      final ok = await loaded.future;
      if (!ok) return null;

      final sw = img.naturalWidth;
      final sh = img.naturalHeight;
      if (sw <= 0 || sh <= 0) return null;
      final side = math.min(sw, sh);
      final sx = (sw - side) * 0.5;
      final sy = sh > sw ? (sh - side) * 0.10 : (sh - side) * 0.5;
      ctx.drawImage(img, sx, sy, side, side, 0, 0, targetSize, targetSize);
    } finally {
      web.URL.revokeObjectURL(url);
    }
  }

  final imageData = ctx.getImageData(0, 0, targetSize, targetSize);
  final rgba = Uint8List.fromList(imageData.data.toDart);

  final rawName = file.name;
  final cleanName = rawName.isEmpty
      ? null
      : rawName.replaceFirst(RegExp(r'\.[^.]+$'), '').trim();

  return CapturedPhoto(
    rgba: rgba,
    width: targetSize,
    height: targetSize,
    suggestedTitle:
        (cleanName != null && cleanName.isNotEmpty && cleanName.length <= 20)
            ? cleanName
            : null,
  );
}

Future<PhotoTraceResult> processPhoto(
  CapturedPhoto photo, {
  double detail = 0.45,
  bool includeInnerLines = true,
}) async {
  final worker = _ensureWorker();
  if (worker != null) {
    final id = _nextRequestId++;
    final completer = Completer<JSObject>();
    _pending[id] = completer;

    final msg = JSObject();
    msg.setProperty('id'.toJS, id.toJS);
    final mask = photo.semanticMask;
    if (mask != null) {
      msg.setProperty('type'.toJS, 'processSemantic'.toJS);
      msg.setProperty('semanticMask'.toJS, mask.toJS);
    } else {
      msg.setProperty('type'.toJS, 'process'.toJS);
    }
    msg.setProperty('rgba'.toJS, photo.rgba.toJS);
    msg.setProperty('width'.toJS, photo.width.toJS);
    msg.setProperty('height'.toJS, photo.height.toJS);
    msg.setProperty('detail'.toJS, detail.toJS);
    msg.setProperty('includeInnerLines'.toJS, includeInnerLines.toJS);
    worker.postMessage(msg);

    try {
      final resp = await completer.future.timeout(const Duration(seconds: 25));
      final ok = resp.getProperty<JSBoolean?>('ok'.toJS)?.toDart ?? false;
      if (ok) {
        final jsonStr = resp.getProperty<JSString?>('resultJson'.toJS)?.toDart;
        if (jsonStr != null && jsonStr.isNotEmpty) {
          return PhotoTraceResult.fromJsonString(jsonStr);
        }
      }
    } catch (_) {
      _pending.remove(id);
      _workerBroken = true;
    }
  }

  return tracePhotoFallback(
    photo.rgba,
    photo.width,
    photo.height,
    detail: detail,
    includeInnerLines: includeInnerLines,
  );
}
