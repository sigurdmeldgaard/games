Future<bool> enableWakeLock({void Function(bool active)? onStateChanged}) async {
  return false;
}

Future<void> disableWakeLock() async {}

Future<bool> toggleFullscreen() async => false;

Future<void> exitFullscreen() async {}
