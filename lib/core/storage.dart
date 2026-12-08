import 'dart:typed_data';

import 'storage_stub.dart' if (dart.library.js_interop) 'storage_web.dart' as impl;

class PlayBoxStorage {
  PlayBoxStorage._();
  static final PlayBoxStorage instance = PlayBoxStorage._();

  String? getString(String key) => impl.getItem(key);

  void setString(String key, String value) => impl.setItem(key, value);

  int getInt(String key, {int defaultValue = 0}) {
    final raw = getString(key);
    if (raw == null) return defaultValue;
    return int.tryParse(raw) ?? defaultValue;
  }

  void setInt(String key, int value) => setString(key, value.toString());

  bool getBool(String key, {bool defaultValue = false}) {
    final raw = getString(key);
    if (raw == null) return defaultValue;
    return raw == 'true';
  }

  void setBool(String key, bool value) => setString(key, value ? 'true' : 'false');

  int getBestScore(String gameId, {String suffix = ''}) {
    final key = suffix.isEmpty ? 'best_$gameId' : 'best_${gameId}_$suffix';
    return getInt(key);
  }

  bool recordHighScore(String gameId, int score, {String suffix = ''}) {
    final current = getBestScore(gameId, suffix: suffix);
    if (score > current) {
      final key = suffix.isEmpty ? 'best_$gameId' : 'best_${gameId}_$suffix';
      setInt(key, score);
      return true;
    }
    return false;
  }

  int getStars(String gameId) => getInt('stars_$gameId');

  void addStars(String gameId, int count) {
    if (count <= 0) return;
    setInt('stars_$gameId', getStars(gameId) + count);
  }

  int getTotalStars(Iterable<String> gameIds) {
    var total = 0;
    for (final id in gameIds) {
      total += getStars(id);
    }
    return total;
  }

  void downloadPng(Uint8List bytes, String filename) {
    impl.downloadPng(bytes, filename);
  }
}
