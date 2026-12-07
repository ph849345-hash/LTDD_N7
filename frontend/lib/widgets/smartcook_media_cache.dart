import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';

/// Bộ nhớ đệm bytes cho ảnh chọn từ thiết bị/trình duyệt để hiển thị đồng nhất trên Web và Android.
class SmartCookMediaCache {
  SmartCookMediaCache._();

  static final Map<String, Uint8List> _cache = <String, Uint8List>{};
  static const int _maxEntries = 48;

  static Uint8List? getBytes(String path) {
    if (path.isEmpty) return null;
    final clean = path.startsWith('file://') ? path.substring(7) : path;
    return _cache[path] ?? _cache[clean];
  }

  static void putBytes(String path, Uint8List bytes) {
    if (path.isEmpty) return;
    if (_cache.length >= _maxEntries && !_cache.containsKey(path)) {
      _cache.remove(_cache.keys.first);
    }
    _cache[path] = bytes;
  }

  static Future<Uint8List> cacheXFile(XFile file) async {
    final existing = getBytes(file.path);
    if (existing != null) return existing;
    final bytes = await file.readAsBytes();
    putBytes(file.path, bytes);
    return bytes;
  }
}
