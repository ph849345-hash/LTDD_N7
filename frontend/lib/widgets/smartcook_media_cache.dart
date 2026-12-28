import 'dart:collection';
import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';

/// Bộ nhớ đệm bytes cho ảnh chọn từ thiết bị/trình duyệt để hiển thị đồng nhất trên Web và Android.
/// Giới hạn cả số mục (48) và tổng dung lượng RAM (24 MB) theo LRU.
class SmartCookMediaCache {
  SmartCookMediaCache._();

  static final LinkedHashMap<String, Uint8List> _cache =
      LinkedHashMap<String, Uint8List>();
  static const int _maxEntries = 48;
  static const int _maxTotalBytes = 24 * 1024 * 1024;
  static int _totalBytes = 0;

  static int get entryCount => _cache.length;
  static int get totalBytes => _totalBytes;

  static String _cleanPath(String path) =>
      path.startsWith('file://') ? path.substring(7) : path;

  static Uint8List? getBytes(String path) {
    if (path.isEmpty) return null;
    final clean = _cleanPath(path);
    final key = _cache.containsKey(path)
        ? path
        : (_cache.containsKey(clean) ? clean : null);
    if (key == null) return null;
    final hit = _cache.remove(key);
    if (hit != null) {
      _cache[key] = hit;
    }
    return hit;
  }

  static void putBytes(String path, Uint8List bytes) {
    if (path.isEmpty || bytes.isEmpty) return;
    if (bytes.lengthInBytes > _maxTotalBytes ~/ 3) return;
    final key = _cleanPath(path);
    final prev = _cache.remove(key) ?? _cache.remove(path);
    if (prev != null) {
      _totalBytes -= prev.lengthInBytes;
    }
    _cache[key] = bytes;
    _totalBytes += bytes.lengthInBytes;
    while ((_cache.length > _maxEntries || _totalBytes > _maxTotalBytes) &&
        _cache.isNotEmpty) {
      final oldestKey = _cache.keys.first;
      final removed = _cache.remove(oldestKey);
      if (removed != null) {
        _totalBytes -= removed.lengthInBytes;
      }
    }
  }

  static Future<Uint8List> cacheXFile(XFile file) async {
    final existing = getBytes(file.path);
    if (existing != null) return existing;
    final bytes = await file.readAsBytes();
    putBytes(file.path, bytes);
    return bytes;
  }

  static void clear() {
    _cache.clear();
    _totalBytes = 0;
  }
}
