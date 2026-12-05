import 'package:flutter_test/flutter_test.dart';
import 'package:reqres_in/src/features/auth/data/models/auth_models.dart';

void main() {
  // DummyJSON trả 500 khi body có `"expiresInMins": null` (bắt được khi kiểm
  // refresh trên emulator): không truyền thì phải bỏ hẳn key để server dùng
  // mặc định 60 phút.
  group('expiresInMins', () {
    test('refresh request omits expiresInMins when null', () {
      final json = const RefreshRequest(refreshToken: 'r').toJson();

      expect(json, {'refreshToken': 'r'});
    });

    test('refresh request keeps expiresInMins when set', () {
      final json = const RefreshRequest(
        refreshToken: 'r',
        expiresInMins: 5,
      ).toJson();

      expect(json, {'refreshToken': 'r', 'expiresInMins': 5});
    });

    test('login request omits expiresInMins when null', () {
      final json = const LoginRequest(username: 'u', password: 'p').toJson();

      expect(json, {'username': 'u', 'password': 'p'});
    });
  });
}
