import 'dart:typed_data';

import 'custom_photo_template.dart';
import 'photo_worker_bridge_stub.dart'
    if (dart.library.js_interop) 'photo_worker_bridge_web.dart' as impl;

/// Square RGBA image decoded from a camera snap or photo library file,
/// optionally enriched with on-device MediaPipe 6-class person segmentation,
/// compact facial landmarks, and body pose anchors.
class CapturedPhoto {
  const CapturedPhoto({
    required this.rgba,
    required this.width,
    required this.height,
    this.suggestedTitle,
    this.semanticMask,
    this.faceData,
    this.poseAnchors,
  });

  final Uint8List rgba;
  final int width;
  final int height;
  final String? suggestedTitle;

  /// Optional `[width * height]` 6-class MediaPipe segmentation mask:
  /// `0=bg, 1=hair, 2=body-skin, 3=face-skin, 4=clothes, 5=accessories`.
  final Uint8List? semanticMask;

  /// Compact 478-landmark subset for clean storybook face rendering & auto-crown.
  final StorybookFaceData? faceData;

  /// Body pose anchors (shoulders/wrists/hips) for auto-placed wings & wand.
  final PoseAnchors? poseAnchors;

  bool get hasSemanticPerson => semanticMask != null;
}

/// Platform bridge for capturing photos, running on-device MediaPipe Vision
/// person/face/pose analysis, and invoking the `package:ndarray` Wasm Worker.
class PhotoWorkerBridge {
  PhotoWorkerBridge._();

  static final PhotoWorkerBridge instance = PhotoWorkerBridge._();

  bool get supportsPhotoCapture => impl.supportsPhotoCapture;

  /// Pre-warms `native_math.wasm`, `photo_worker.wasm`, and MediaPipe Vision
  /// models in the background.
  Future<bool> warmup() => impl.warmupWorker();

  /// Opens the native camera (when [preferCamera] is true) or photo picker,
  /// invokes [onFileSelected] immediately once a file is chosen (before
  /// on-device analysis begins), runs MediaPipe auto-centering + segmentation +
  /// face/pose detection when available, and returns `[targetSize x targetSize]` RGBA.
  Future<CapturedPhoto?> pickAndDecodePhoto({
    required bool preferCamera,
    int targetSize = 360,
    void Function()? onFileSelected,
  }) =>
      impl.pickAndDecodePhoto(
        preferCamera: preferCamera,
        targetSize: targetSize,
        onFileSelected: onFileSelected,
      );

  /// Runs the photo-to-coloring-book pipeline via the `ndarray` Wasm Web Worker
  /// (using semantic person mode when [CapturedPhoto.semanticMask] is present).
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
