import 'package:flutter_test/flutter_test.dart';
import 'package:smartcook/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Demo login opens SmartCook without remote API', () async {
    final state = AppState();
    final result = await state.login('demo@smartcook.local', 'SmartCook123!');
    expect(result, isTrue);
    expect(state.isLoggedIn, isTrue);
    expect(state.displayName, isNotEmpty);
    state.dispose();
  });

  test('Demo login validates email and password', () async {
    final state = AppState();
    final result = await state.login('bad-email', '123');
    expect(result, isFalse);
    expect(state.isLoggedIn, isFalse);
    expect(state.errorMessage, isNotEmpty);
    state.dispose();
  });
}
