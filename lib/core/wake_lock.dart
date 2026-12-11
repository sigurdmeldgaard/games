import 'package:flutter/foundation.dart';

import 'wake_lock_stub.dart'
    if (dart.library.js_interop) 'wake_lock_web.dart' as impl;

class ScreenKeepAwake {
  ScreenKeepAwake._();
  static final ScreenKeepAwake instance = ScreenKeepAwake._();

  final ValueNotifier<bool> isActive = ValueNotifier<bool>(false);
  final ValueNotifier<bool> isFullscreen = ValueNotifier<bool>(false);

  Future<bool> enable() async {
    final ok = await impl.enableWakeLock(
      onStateChanged: (active) => isActive.value = active,
    );
    isActive.value = ok;
    return ok;
  }

  Future<void> disable() async {
    await impl.disableWakeLock();
    isActive.value = false;
  }

  Future<void> toggleFullscreen() async {
    final fs = await impl.toggleFullscreen();
    isFullscreen.value = fs;
  }

  Future<void> exitFullscreenIfNeeded() async {
    if (isFullscreen.value) {
      await impl.exitFullscreen();
      isFullscreen.value = false;
    }
  }
}
