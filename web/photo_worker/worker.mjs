// ES-module Web Worker hosting the `package:ndarray` dart2wasm photo engine.
// Instantiates `native_math.wasm` + `photo_worker.wasm` lazily on first use,
// keeps all image processing off the UI thread, and answers postMessage jobs.

import { instantiateDartWasmApp } from './ndarray_wasm_loader.mjs';
import * as dartSupport from './photo_worker.mjs';

let initPromise = null;

function ensureInitialized() {
  if (!initPromise) {
    initPromise = instantiateDartWasmApp({
      nativeMath: fetch(new URL('./native_math.wasm', import.meta.url)),
      dartWasm: fetch(new URL('./photo_worker.wasm', import.meta.url)),
      dartSupport,
      onStdout: (text) => console.debug('[photo_worker]', text),
      onStderr: (text) => console.warn('[photo_worker]', text),
    }).then((handle) => {
      if (typeof globalThis.__processPhotoColoring !== 'function') {
        throw new Error('photo_worker.wasm did not register __processPhotoColoring');
      }
      return handle;
    });
  }
  return initPromise;
}

self.onmessage = async (event) => {
  const msg = event.data;
  if (!msg || typeof msg !== 'object') return;
  const { id, type } = msg;

  if (type === 'warmup') {
    try {
      await ensureInitialized();
      self.postMessage({ id, ok: true, ready: true });
    } catch (err) {
      self.postMessage({
        id,
        ok: false,
        error: err instanceof Error ? err.message : String(err),
      });
    }
    return;
  }

  if (type === 'process' || type === 'processSemantic') {
    try {
      await ensureInitialized();
      const rgba =
        msg.rgba instanceof Uint8Array
          ? msg.rgba
          : new Uint8Array(msg.rgba);
      const width = Number(msg.width) | 0;
      const height = Number(msg.height) | 0;
      const detail = Number(msg.detail ?? 0.45);
      const includeInnerLines = Boolean(msg.includeInnerLines ?? true);

      let jsonStr;
      if (
        type === 'processSemantic' &&
        msg.semanticMask &&
        typeof globalThis.__processSemanticPhoto === 'function'
      ) {
        const mask =
          msg.semanticMask instanceof Uint8Array
            ? msg.semanticMask
            : new Uint8Array(msg.semanticMask);
        jsonStr = globalThis.__processSemanticPhoto(
          rgba,
          mask,
          width,
          height,
          detail,
          includeInnerLines,
        );
      } else {
        jsonStr = globalThis.__processPhotoColoring(
          rgba,
          width,
          height,
          detail,
          includeInnerLines,
        );
      }
      self.postMessage({
        id,
        ok: true,
        resultJson: String(jsonStr),
      });
    } catch (err) {
      self.postMessage({
        id,
        ok: false,
        error: err instanceof Error ? err.message : String(err),
      });
    }
  }
};
