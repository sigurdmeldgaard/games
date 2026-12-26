import 'dart:typed_data';

import 'custom_photo_template.dart';
import 'photo_worker_bridge_stub.dart'
    if (dart.library.js_interop) 'photo_worker_bridge_web.dart' as impl;

/// Square RGBA image decoded from a camera snap or photo library file.
class CapturedPhoto {
  const CapturedPhoto({
    required this.rgba,
    required this.width,
    required this.height,
    this.suggestedTitle,
  });

  final Uint8List rgba;
  final int width;
  final int height;
  final String? suggestedTitle;
}

/// Platform bridge for capturing photos and invoking the `package:ndarray`
/// Wasm Web Worker (`web/photo_worker/worker.mjs`).
class PhotoWorkerBridge {
  PhotoWorkerBridge._();

  static final PhotoWorkerBridge instance = PhotoWorkerBridge._();

  bool get supportsPhotoCapture => impl.supportsPhotoCapture;

  /// Pre-warms `native_math.wasm` + `photo_worker.wasm` in the background.
  Future<bool> warmup() => impl.warmupWorker();

  /// Opens the native camera (when [preferCamera] is true) or photo picker,
  /// center-crops to a square, and returns `[targetSize x targetSize]` RGBA.
  Future<CapturedPhoto?> pickAndDecodePhoto({
    required bool preferCamera,
    int targetSize = 192,
  }) =>
      impl.pickAndDecodePhoto(
        preferCamera: preferCamera,
        targetSize: targetSize,
      );

  /// Runs the photo-to-coloring-book pipeline via the `ndarray` Wasm Web Worker
  /// (falling back gracefully if Wasm workers are unavailable).
  Future<PhotoTraceResult> processPhoto(
    CapturedPhoto photo, {
    double detail = 0.45,
    bool includeInnerLines = true,
  }) =>
      impl.processPhoto(
        photo,
        detail: detail,
        includeInnerLines: includeInnerLines,
      );
}
