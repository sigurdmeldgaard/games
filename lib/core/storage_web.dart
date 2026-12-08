import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

const _prefix = 'playbox_v1_';

String? getItem(String key) {
  try {
    return web.window.localStorage.getItem('$_prefix$key');
  } catch (_) {
    return null;
  }
}

void setItem(String key, String value) {
  try {
    web.window.localStorage.setItem('$_prefix$key', value);
  } catch (_) {
    // Ignore storage quota or private mode errors.
  }
}

void downloadPng(Uint8List bytes, String filename) {
  try {
    final blob = web.Blob(
      [bytes.toJS].toJS,
      web.BlobPropertyBag(type: 'image/png'),
    );
    final url = web.URL.createObjectURL(blob);
    final anchor = web.document.createElement('a') as web.HTMLAnchorElement;
    anchor.href = url;
    anchor.download = filename;
    anchor.click();
    web.URL.revokeObjectURL(url);
  } catch (_) {
    // Ignore if blocked.
  }
}
