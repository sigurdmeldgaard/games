import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

JSObject? _sentinel;
bool _wantWakeLock = false;
bool _visibilityListenerAttached = false;
void Function(bool active)? _onStateChanged;

Future<bool> enableWakeLock({void Function(bool active)? onStateChanged}) async {
  _wantWakeLock = true;
  _onStateChanged = onStateChanged;

  if (!_visibilityListenerAttached) {
    _visibilityListenerAttached = true;
    web.document.addEventListener(
      'visibilitychange',
      ((web.Event _) {
        if (_wantWakeLock && web.document.visibilityState == 'visible') {
          _acquire();
        }
      }).toJS,
    );
  }

  return _acquire();
}

Future<bool> _acquire() async {
  try {
    final nav = web.window.navigator as JSObject;
    if (!nav.has('wakeLock')) {
      _onStateChanged?.call(false);
      return false;
    }
    final wakeLock = nav.getProperty<JSObject?>('wakeLock'.toJS);
    if (wakeLock == null) {
      _onStateChanged?.call(false);
      return false;
    }
    final promise = wakeLock.callMethod<JSPromise<JSObject>>(
      'request'.toJS,
      'screen'.toJS,
    );
    final sentinel = await promise.toDart;
    _sentinel = sentinel;
    sentinel.callMethod<JSAny?>(
      'addEventListener'.toJS,
      'release'.toJS,
      ((JSAny? _) {
        _sentinel = null;
        _onStateChanged?.call(false);
      }).toJS,
    );
    _onStateChanged?.call(true);
    return true;
  } catch (_) {
    _onStateChanged?.call(false);
    return false;
  }
}

Future<void> disableWakeLock() async {
  _wantWakeLock = false;
  try {
    final s = _sentinel;
    _sentinel = null;
    if (s != null) {
      final promise = s.callMethod<JSPromise<JSAny?>>('release'.toJS);
      await promise.toDart;
    }
  } catch (_) {
    // Ignore already-released sentinel.
  }
  _onStateChanged?.call(false);
}

Future<bool> toggleFullscreen() async {
  try {
    if (web.document.fullscreenElement != null) {
      await web.document.exitFullscreen().toDart;
      return false;
    } else {
      final root = web.document.documentElement;
      if (root != null) {
        await root.requestFullscreen().toDart;
        return true;
      }
    }
  } catch (_) {
    // Ignore if blocked by browser policy.
  }
  return web.document.fullscreenElement != null;
}

Future<void> exitFullscreen() async {
  try {
    if (web.document.fullscreenElement != null) {
      await web.document.exitFullscreen().toDart;
    }
  } catch (_) {}
}
