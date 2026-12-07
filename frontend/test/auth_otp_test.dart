import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartcook/core/app_theme.dart';
import 'package:smartcook/screens/auth_screen.dart';
import 'package:smartcook/services/api_service.dart';
import 'package:smartcook/state/app_state.dart';
import 'package:smartcook/widgets/common.dart';
import 'package:smartcook/widgets/phone_simulator_shell.dart';

Widget _wrapWithTheme(Widget child) {
  return SmartCookMotionScope(
    data: const SmartCookMotionData(userEnabled: false, systemDisableAnimations: true),
    child: MaterialApp(
      theme: AppTheme.light,
      home: child,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('ApiService SMS OTP tests', () {
    test('requestRegistrationOtp and verifyRegistrationOtp send expected JSON payloads', () async {
      final capturedPaths = <String>[];
      final capturedBodies = <Map<String, dynamic>>[];

      final mockClient = MockClient((request) async {
        capturedPaths.add(request.url.path);
        capturedBodies.add(jsonDecode(request.body) as Map<String, dynamic>);

        if (request.url.path == '/api/auth/register/request-otp') {
          return http.Response(
            jsonEncode({
              'phone': '0912345678',
              'maskedPhone': '091****678',
              'deliveredToCarrier': true,
              'deliveryMode': 'SMS_PROVIDER',
              'providerName': 'Android SMS Gateway',
              'providerMessageId': 'sms-001',
              'cooldownSeconds': 60,
              'expiresInSeconds': 300,
              'message': 'Mã OTP đã được gửi qua SMS tới số điện thoại của bạn.',
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }

        return http.Response(
          jsonEncode({
            'registered': true,
            'phone': '0912345678',
            'message': 'Xác thực thành công. Vui lòng đăng nhập.',
          }),
          201,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final api = ApiService(baseUrl: 'http://localhost:8081', client: mockClient);
      final dispatch = await api.requestRegistrationOtp(
        fullName: 'Nguyễn Minh Anh',
        phone: '0912345678',
        password: 'Password123',
        email: 'anh@smartcook.vn',
      );
      expect(dispatch['providerName'], equals('Android SMS Gateway'));
      expect(dispatch['maskedPhone'], equals('091****678'));

      final verified = await api.verifyRegistrationOtp(
        fullName: 'Nguyễn Minh Anh',
        phone: '0912345678',
        password: 'Password123',
        otp: '123456',
        email: 'anh@smartcook.vn',
      );
      expect(verified['registered'], isTrue);
      expect(capturedPaths, equals(['/api/auth/register/request-otp', '/api/auth/register/verify-otp']));
      expect(capturedBodies[0]['email'], equals('anh@smartcook.vn'));
      expect(capturedBodies[1]['otp'], equals('123456'));
    });

    test('requestRegistrationOtp surfaces backend errors and timeouts cleanly', () async {
      final errorClient = MockClient((_) async {
        return http.Response(
          jsonEncode({'message': 'Vui lòng đợi 45 giây trước khi yêu cầu gửi lại mã OTP.'}),
          429,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });
      final api = ApiService(baseUrl: 'http://localhost:8081', client: errorClient);

      expect(
        () => api.requestRegistrationOtp(
          fullName: 'Minh Anh',
          phone: '0912345678',
          password: 'Password123',
        ),
        throwsA(predicate((e) => e.toString().contains('45 giây'))),
      );

      final timeoutClient = MockClient((_) => throw TimeoutException('timeout'));
      final timeoutApi = ApiService(baseUrl: 'http://localhost:8081', client: timeoutClient);
      expect(
        () => timeoutApi.requestRegistrationOtp(
          fullName: 'Minh Anh',
          phone: '0912345678',
          password: 'Password123',
        ),
        throwsA(predicate((e) => e.toString().contains('quá thời gian'))),
      );
    });
  });

  group('RegisterScreen & OtpVerificationScreen widget tests', () {
    testWidgets('Full SMS OTP registration returns phone to AuthScreen without auto-login', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var requestOtpCalls = 0;
      var verifyOtpCalls = 0;
      final mockClient = MockClient((request) async {
        if (request.url.path == '/api/auth/register/request-otp') {
          requestOtpCalls++;
          return http.Response(
            jsonEncode({
              'phone': '0912345678',
              'maskedPhone': '091****678',
              'deliveredToCarrier': true,
              'deliveryMode': 'SMS_PROVIDER',
              'providerName': 'Android SMS Gateway',
              'cooldownSeconds': 60,
              'expiresInSeconds': 300,
              'message': 'Mã OTP đã được gửi qua SMS tới số điện thoại của bạn.',
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        verifyOtpCalls++;
        return http.Response(
          jsonEncode({
            'registered': true,
            'phone': '0912345678',
            'message': 'Xác thực số điện thoại và tạo tài khoản thành công.',
          }),
          201,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final state = AppState(apiService: ApiService(baseUrl: 'http://localhost:8081', client: mockClient));
      addTearDown(state.dispose);

      await tester.pumpWidget(_wrapWithTheme(AuthScreen(state: state)));
      await tester.pump();

      // Chuyển sang màn Đăng ký qua SMS
      await tester.ensureVisible(find.text('Đăng ký qua SMS'));
      await tester.pump();
      await tester.tap(find.text('Đăng ký qua SMS'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();

      expect(find.byType(RegisterScreen), findsOneWidget);
      expect(find.text('Nhận mã xác thực SMS'), findsOneWidget);

      // Điền đầy đủ thông tin hợp lệ trên RegisterScreen
      final fields = find.descendant(
        of: find.byType(RegisterScreen),
        matching: find.byType(TextField),
      );
      await tester.enterText(fields.at(0), 'Nguyễn Minh Anh');
      await tester.enterText(fields.at(1), '+84 912 345 678');
      await tester.enterText(fields.at(2), 'minhanh@smartcook.vn');
      await tester.enterText(fields.at(3), 'Password123');
      await tester.enterText(fields.at(4), 'Password123');

      await tester.ensureVisible(find.byType(CheckboxListTile));
      await tester.pump();
      await tester.tap(find.byType(Checkbox));
      await tester.pump();

      await tester.ensureVisible(find.text('Nhận mã xác thực SMS'));
      await tester.pump();
      await tester.tap(find.text('Nhận mã xác thực SMS'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();

      // Đã sang màn xác thực OTP
      expect(find.byType(SnackBar), findsNothing);
      expect(find.textContaining('tối thiểu'), findsNothing);
      expect(find.textContaining('chưa hợp lệ'), findsNothing);
      expect(find.textContaining('chưa khớp'), findsNothing);
      expect(find.textContaining('định dạng'), findsNothing);
      expect(requestOtpCalls, equals(1));
      expect(find.text('Xác thực SMS OTP'), findsOneWidget);
      expect(find.text('Đã gửi SMS qua Android SMS Gateway'), findsOneWidget);
      expect(find.textContaining('091****678'), findsOneWidget);

      final otpField = find.descendant(
        of: find.byType(OtpVerificationScreen),
        matching: find.byType(TextField),
      );

      // Nhập thiếu 6 số -> báo lỗi ngay trên màn hình
      await tester.enterText(otpField, '123');
      await tester.tap(find.text('Xác thực & Hoàn tất'));
      await tester.pump();
      expect(find.text('Vui lòng nhập đủ 6 chữ số OTP.'), findsOneWidget);

      // Nhập đủ 6 số -> hiển thị dialog thành công -> quay về AuthScreen
      await tester.enterText(otpField, '654321');
      await tester.tap(find.text('Xác thực & Hoàn tất'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();

      expect(verifyOtpCalls, equals(1));
      expect(find.text('Đăng ký thành công'), findsOneWidget);
      await tester.tap(find.text('Về trang Đăng nhập'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();

      // Quay về AuthScreen, điền sẵn SĐT đã đăng ký và KHÔNG tự động đăng nhập
      expect(state.isLoggedIn, isFalse);
      final identifierField = tester.widget<SmartCookTextField>(find.byType(SmartCookTextField).first);
      expect(identifierField.controller.text, equals('0912345678'));
    });

    testWidgets('OtpVerificationScreen shows API error on wrong OTP and supports changing phone number', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({'message': 'Mã OTP chưa chính xác. Bạn còn 4 lần thử.'}),
          400,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final state = AppState(apiService: ApiService(baseUrl: 'http://localhost:8081', client: mockClient));
      addTearDown(state.dispose);

      await tester.pumpWidget(_wrapWithTheme(
        OtpVerificationScreen(
          state: state,
          fullName: 'Nguyễn Minh Anh',
          phone: '0912345678',
          password: 'Password123',
          initialDispatch: const {
            'phone': '0912345678',
            'maskedPhone': '091****678',
            'deliveryMode': 'SMS_PROVIDER',
            'providerName': 'Android SMS Gateway',
            'cooldownSeconds': 60,
            'expiresInSeconds': 300,
            'message': 'Mã OTP đã được gửi qua SMS tới số điện thoại của bạn.',
          },
        ),
      ));
      await tester.pump();

      await tester.enterText(find.byType(TextField).first, '000000');
      await tester.tap(find.text('Xác thực & Hoàn tất'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Mã OTP chưa chính xác. Bạn còn 4 lần thử.'), findsOneWidget);
      expect(find.text('Đổi số điện thoại'), findsOneWidget);
    });
  });

  group('PhoneSimulatorShell tests', () {
    testWidgets('Simulates mobile MediaQuery on desktop viewport and toggles presets cleanly', (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      Size? reportedSize;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => PhoneSimulatorShell(
            apiConnected: true,
            forceEnable: true,
            child: child ?? const SizedBox.shrink(),
          ),
          home: Builder(
            builder: (context) {
              reportedSize = MediaQuery.sizeOf(context);
              return const Scaffold(body: Center(child: Text('SmartCook Sim')));
            },
          ),
        ),
      );
      await tester.pump();

      expect(find.text('SmartCook • API CONNECTED'), findsOneWidget);
      expect(reportedSize, equals(const Size(412, 915)));

      await tester.tap(find.text('iPhone 15'));
      await tester.pump();
      expect(reportedSize, equals(const Size(393, 852)));

      await tester.tap(find.text('Toàn màn hình'));
      await tester.pump();
      expect(reportedSize, equals(const Size(1280, 720)));
      expect(find.text('Bật khung điện thoại'), findsOneWidget);

      await tester.tap(find.text('Bật khung điện thoại'));
      await tester.pump();
      expect(reportedSize, equals(const Size(393, 852)));
    });
  });
}
