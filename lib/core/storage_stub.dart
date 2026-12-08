import 'dart:typed_data';

final Map<String, String> _memory = {};

String? getItem(String key) => _memory[key];

void setItem(String key, String value) {
  _memory[key] = value;
}

void downloadPng(Uint8List bytes, String filename) {
  // No-op outside browser.
}
