import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:web/web.dart' as web;

import '../core/app_theme.dart';
import 'sc_icon.dart';

bool get webCameraCaptureSupported => true;

/// Mở khung xem trước camera thật của trình duyệt và trả về ảnh vừa chụp.
/// Trả về `null` nếu người dùng bấm Hủy.
Future<XFile?> captureWithWebCamera(BuildContext context) {
  return showDialog<XFile>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _WebCameraDialog(),
  );
}

class _WebCameraDialog extends StatefulWidget {
  const _WebCameraDialog();

  @override
  State<_WebCameraDialog> createState() => _WebCameraDialogState();
}

class _WebCameraDialogState extends State<_WebCameraDialog> {
  late final web.HTMLVideoElement _video;
  late final String _viewType;
  web.MediaStream? _stream;
  bool _ready = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _video = web.HTMLVideoElement()
      ..autoplay = true
      ..muted = true
      ..playsInline = true;
    _video.style
      ..setProperty('width', '100%')
      ..setProperty('height', '100%')
      ..setProperty('object-fit', 'cover')
      ..setProperty('background', '#000');
    _viewType = 'smartcook-web-camera-${DateTime.now().microsecondsSinceEpoch}';
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int _) => _video);
    _startCamera();
  }

  Future<void> _startCamera() async {
    try {
      final constraints = web.MediaStreamConstraints(
        video: {
          'facingMode': {'ideal': 'environment'},
          'width': {'ideal': 1920},
          'height': {'ideal': 1080},
        }.jsify()!,
      );
      final stream = await web.window.navigator.mediaDevices.getUserMedia(constraints).toDart;
      if (!mounted) {
        _stopTracks(stream);
        return;
      }
      _stream = stream;
      _video.srcObject = stream;
      try {
        await _video.play().toDart;
      } catch (_) {
        // Trình duyệt có thể tự phát video nhờ thuộc tính autoplay.
      }
      if (mounted) setState(() => _ready = true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _friendlyError(e.toString()));
    }
  }

  String _friendlyError(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('notallowed') || lower.contains('permission')) {
      return 'Trình duyệt đang chặn quyền camera. Hãy bấm biểu tượng ổ khóa cạnh thanh địa chỉ, '
          'cho phép Camera rồi mở lại.';
    }
    if (lower.contains('notfound') || lower.contains('devicesnotfound')) {
      return 'Không tìm thấy camera trên thiết bị này.';
    }
    if (lower.contains('notreadable') || lower.contains('trackstart')) {
      return 'Camera đang được ứng dụng khác sử dụng. Hãy đóng ứng dụng đó rồi thử lại.';
    }
    return 'Không thể mở camera của trình duyệt. Hãy dùng "Chọn ảnh từ thư viện" thay thế.';
  }

  void _stopTracks(web.MediaStream stream) {
    for (final track in stream.getTracks().toDart) {
      track.stop();
    }
  }

  void _capture() {
    final width = _video.videoWidth;
    final height = _video.videoHeight;
    if (!_ready || width == 0 || height == 0) return;

    final canvas = web.HTMLCanvasElement()
      ..width = width
      ..height = height;
    final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D;
    ctx.drawImage(_video, 0, 0);
    final dataUrl = canvas.toDataURL('image/jpeg', 0.92.toJS);
    final bytes = base64Decode(dataUrl.substring(dataUrl.indexOf(',') + 1));
    final file = XFile.fromData(
      bytes,
      mimeType: 'image/jpeg',
      name: 'smartcook_camera_${DateTime.now().millisecondsSinceEpoch}.jpg',
      length: bytes.length,
    );
    Navigator.of(context).pop(file);
  }

  @override
  void dispose() {
    final stream = _stream;
    if (stream != null) _stopTracks(stream);
    _video.srcObject = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scColors;
    final t = context.scText;
    return Dialog(
      backgroundColor: c.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SmartCookSvgIcon('camera', size: 20, color: c.primary),
                  const SizedBox(width: 8),
                  Expanded(child: Text('Chụp ảnh tủ lạnh bằng camera', style: t.h3)),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Bật sáng đèn tủ, chụp rõ từng ngăn hoặc mở túi/hộp để AI nhận biết đủ cả đồ tươi lẫn đồ sắp hỏng.',
                style: t.caption,
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: AspectRatio(
                  aspectRatio: 4 / 3,
                  child: _error != null
                      ? Container(
                          color: c.surfaceSecondary,
                          padding: const EdgeInsets.all(18),
                          alignment: Alignment.center,
                          child: Text(
                            _error!,
                            textAlign: TextAlign.center,
                            style: t.bodyMedium.copyWith(color: c.error),
                          ),
                        )
                      : Stack(
                          fit: StackFit.expand,
                          children: [
                            HtmlElementView(viewType: _viewType),
                            if (!_ready)
                              Container(
                                color: Colors.black54,
                                alignment: Alignment.center,
                                child: CircularProgressIndicator(color: c.primary),
                              ),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(_error == null ? 'Hủy' : 'Đóng'),
                    ),
                  ),
                  if (_error == null) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _ready ? _capture : null,
                        icon: SmartCookSvgIcon('camera', size: 18, color: c.buttonPrimaryFg),
                        label: const Text('Chụp ảnh'),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
