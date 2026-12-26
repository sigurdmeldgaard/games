import 'custom_photo_template.dart';
import 'photo_fallback_tracer.dart';
import 'photo_worker_bridge.dart';

bool get supportsPhotoCapture => false;

Future<bool> warmupWorker() async => false;

Future<CapturedPhoto?> pickAndDecodePhoto({
  required bool preferCamera,
  int targetSize = 360,
  void Function()? onFileSelected,
}) async =>
    null;

Future<PhotoTraceResult> processPhoto(
  CapturedPhoto photo, {
  double detail = 0.45,
  bool includeInnerLines = true,
}) async {
  return tracePhotoFallback(
    photo.rgba,
    photo.width,
    photo.height,
    detail: detail,
    includeInnerLines: includeInnerLines,
  );
}
