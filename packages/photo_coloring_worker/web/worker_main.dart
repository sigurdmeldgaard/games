import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:photo_coloring_worker/photo_coloring_engine.dart';

const _engine = NdarrayPhotoColoringEngine();

/// Registers `globalThis.__processPhotoColoring` and
/// `globalThis.__processSemanticPhoto` so the thin JS module worker
/// (`web/photo_worker/worker.mjs`) can invoke the `ndarray` Wasm pipelines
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
      final template = _engine.processRgba(
        rgbaJs.toDart,
        widthJs.toDartInt,
        heightJs.toDartInt,
        detail: detailJs.toDartDouble,
        includeInnerLines: includeInnerLinesJs.toDart,
      );
      return jsonEncode(template.toJson()).toJS;
    }).toJS,
  );

  globalContext.setProperty(
    '__processSemanticPhoto'.toJS,
    ((
      JSUint8Array rgbaJs,
      JSUint8Array maskJs,
      JSNumber widthJs,
      JSNumber heightJs,
      JSNumber detailJs,
      JSBoolean includeInnerLinesJs,
    ) {
      final template = _engine.processSemanticPersonRgba(
        rgbaJs.toDart,
        maskJs.toDart,
        widthJs.toDartInt,
        heightJs.toDartInt,
        detail: detailJs.toDartDouble,
        includeInnerLines: includeInnerLinesJs.toDart,
      );
      return jsonEncode(template.toJson()).toJS;
    }).toJS,
  );
}
