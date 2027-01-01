import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

class FamilySyncEvent {
  const FamilySyncEvent({
    required this.channelId,
    required this.actorId,
    required this.domain,
    required this.action,
    required this.summary,
    required this.timestamp,
  });

  final String channelId;
  final String actorId;
  final String domain;
  final String action;
  final String summary;
  final String timestamp;
}

/// Client đồng bộ thời gian thực qua Server-Sent Events (`/api/family-group/stream`).
/// - Trên Mobile/Desktop (`dart:io`): giữ kết nối HTTP SSE stream với auto-reconnect backoff.
/// - Trên Web hoặc khi kết nối gián đoạn: hỗ trợ callback định kỳ nhẹ để dữ liệu gia đình luôn khớp.
class FamilySyncClient {
  FamilySyncClient({
    required this.onSyncEvent,
    required this.onConnectionChanged,
    this.pollInterval = const Duration(seconds: 15),
  });

  final Future<void> Function(FamilySyncEvent event) onSyncEvent;
  final void Function(bool connected) onConnectionChanged;
  final Duration pollInterval;

  http.Client? _streamClient;
  StreamSubscription<String>? _lineSub;
  Timer? _reconnectTimer;
  Timer? _webPollTimer;
  bool _disposed = false;
  bool _running = false;
  String _baseUrl = '';
  String _token = '';
  String _currentUserId = '';

  bool get isConnected => _streamConnected;
  bool _streamConnected = false;

  void start({
    required String baseUrl,
    required String accessToken,
    String currentUserId = '',
  }) {
    if (_disposed) return;
    final cleanBase = baseUrl.trim().replaceAll(RegExp(r'/*$'), '');
    final cleanToken = accessToken.trim();
    if (cleanBase.isEmpty || cleanToken.isEmpty) {
      stop();
      return;
    }
    if (_running &&
        _baseUrl == cleanBase &&
        _token == cleanToken &&
        _currentUserId == currentUserId) {
      return;
    }
    stop();
    _baseUrl = cleanBase;
    _token = cleanToken;
    _currentUserId = currentUserId;
    _running = true;

    if (kIsWeb) {
      _setConnected(true);
      _webPollTimer = Timer.periodic(pollInterval, (_) async {
        if (!_running || _disposed) return;
        await onSyncEvent(
          FamilySyncEvent(
            channelId: '',
            actorId: '',
            domain: 'periodic',
            action: 'refresh',
            summary: '',
            timestamp: DateTime.now().toIso8601String(),
          ),
        );
      });
      return;
    }

    _connectSse();
  }

  void _setConnected(bool value) {
    if (_streamConnected == value) return;
    _streamConnected = value;
    onConnectionChanged(value);
  }

  Future<void> _connectSse() async {
    if (!_running || _disposed) return;
    _cleanupStreamOnly();
    final client = http.Client();
    _streamClient = client;
    try {
      final req = http.Request('GET', Uri.parse('$_baseUrl/api/family-group/stream'));
      req.headers['Authorization'] = 'Bearer $_token';
      req.headers['Accept'] = 'text/event-stream';
      req.headers['Cache-Control'] = 'no-cache';
      if (_baseUrl.toLowerCase().contains('ngrok')) {
        req.headers['ngrok-skip-browser-warning'] = 'true';
      }

      final resp = await client.send(req).timeout(const Duration(seconds: 15));
      if (!_running || _disposed) {
        _cleanupStreamOnly();
        _setConnected(false);
        return;
      }
      if (resp.statusCode == 400 ||
          resp.statusCode == 401 ||
          resp.statusCode == 403 ||
          resp.statusCode == 404) {
        _running = false;
        _cleanupStreamOnly();
        _setConnected(false);
        return;
      }
      final contentType = (resp.headers['content-type'] ?? '').toLowerCase();
      if (resp.statusCode >= 400 ||
          (contentType.isNotEmpty && !contentType.contains('text/event-stream'))) {
        _setConnected(false);
        if (resp.statusCode >= 500) {
          _scheduleReconnect();
        } else {
          _running = false;
          _cleanupStreamOnly();
        }
        return;
      }

      String currentEvent = 'message';
      final dataBuf = StringBuffer();

      _lineSub = resp.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(
        (line) async {
          if (!_running || _disposed) return;
          if (line.isEmpty) {
            final payloadText = dataBuf.toString().trim();
            dataBuf.clear();
            final evName = currentEvent;
            currentEvent = 'message';
            if (payloadText.isNotEmpty) {
              await _handleFrame(evName, payloadText);
            }
            return;
          }
          if (line.startsWith(':')) {
            _setConnected(true);
            return;
          }
          if (line.startsWith('event:')) {
            currentEvent = line.substring(6).trim();
          } else if (line.startsWith('data:')) {
            if (dataBuf.isNotEmpty) dataBuf.write('\n');
            dataBuf.write(line.substring(5).trim());
          }
        },
        onError: (_) {
          _setConnected(false);
          _scheduleReconnect();
        },
        onDone: () {
          _setConnected(false);
          _scheduleReconnect();
        },
        cancelOnError: true,
      );
    } catch (_) {
      _setConnected(false);
      _scheduleReconnect();
    }
  }

  Future<void> _handleFrame(String eventName, String rawJson) async {
    if (eventName == 'connected') {
      _setConnected(true);
      return;
    }
    if (eventName != 'sync') return;
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map) return;
      final ev = FamilySyncEvent(
        channelId: (decoded['channelId'] ?? '').toString(),
        actorId: (decoded['actorId'] ?? '').toString(),
        domain: (decoded['domain'] ?? '').toString(),
        action: (decoded['action'] ?? '').toString(),
        summary: (decoded['summary'] ?? '').toString(),
        timestamp: (decoded['timestamp'] ?? '').toString(),
      );
      if (ev.actorId.isNotEmpty &&
          _currentUserId.isNotEmpty &&
          ev.actorId.toLowerCase() == _currentUserId.toLowerCase()) {
        return;
      }
      await onSyncEvent(ev);
    } catch (_) {}
  }

  void _scheduleReconnect() {
    if (!_running || _disposed) return;
    _cleanupStreamOnly();
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 6), () {
      if (_running && !_disposed) _connectSse();
    });
  }

  void _cleanupStreamOnly() {
    _lineSub?.cancel();
    _lineSub = null;
    try {
      _streamClient?.close();
    } catch (_) {}
    _streamClient = null;
  }

  void stop() {
    _running = false;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _webPollTimer?.cancel();
    _webPollTimer = null;
    _cleanupStreamOnly();
    _setConnected(false);
  }

  void dispose() {
    _disposed = true;
    stop();
  }
}
