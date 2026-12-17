// Chụp ảnh bằng camera thật của trình duyệt (getUserMedia) khi chạy SmartCook trên Web.
//
// `image_picker` trên Chrome/Edge máy tính không thể mở camera (nó chỉ mở hộp thoại
// chọn tệp), nên Web dùng khung xem trước camera riêng. Android/iOS vẫn dùng
// camera hệ điều hành qua `image_picker`.
export 'web_camera_capture_stub.dart'
    if (dart.library.js_interop) 'web_camera_capture_web.dart';
