import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:photo_coloring_worker/photo_coloring_engine.dart';

const _engine = NdarrayPhotoColoringEngine();

/// Registers `globalThis.__processPhotoColoring` so the thin JS module worker
/// (`web/photo_worker/worker.mjs`) can invoke the `ndarray` Wasm pipeline
/// synchronously inside the Web Worker thread.
void main() {
  globalContext.setProperty(
    '__processPhotoColoring'.toJS,
    ((
      JSUint8Array rgbaJs,
      JSNumber widthJs,
      JSNumber heightJs,
      JSNumber detailJs,
      JSBoolean includeInnerLinesJs,
    ) {
      final rgba = rgbaJs.toDart;
      final width = widthJs.toDartInt;
      final height = heightJs.toDartInt;
      final detail = detailJs.toDartDouble;
      final includeInnerLines = includeInnerLinesJs.toDart;

      final template = _engine.processRgba(
        rgba,
        width,
        height,
        detail: detail,
        includeInnerLines: includeInnerLines,
      );
      return jsonEncode(template.toJson()).toJS;
    }).toJS,
  );
}
