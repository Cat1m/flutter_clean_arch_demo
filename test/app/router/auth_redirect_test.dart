import 'package:flutter_test/flutter_test.dart';
import 'package:reqres_in/src/app/router/app_router.dart';
import 'package:reqres_in/src/core/network/failures.dart';
import 'package:reqres_in/src/features/auth/data/models/auth_models.dart';
import 'package:reqres_in/src/features/auth/presentation/cubit/auth_state.dart'
    as auth;

/// Bảng điều hướng theo trạng thái đăng nhập: mỗi ô (state × trang) một test.
/// `null` = ở lại trang hiện tại.
void main() {
  const user = AuthUser(
    id: 1,
    username: 'emilys',
    email: 'emily@example.com',
    firstName: 'Emily',
    lastName: 'Johnson',
    gender: 'female',
    image: 'https://example.com/a.png',
  );

  final states = <String, auth.AuthState>{
    'initial': auth.AuthInitial(),
    'login failed': const auth.AuthFailure(AuthFailure.invalidCredentials),
    'loading': auth.AuthLoading(),
    'logged in': const auth.AuthSuccess(user),
    'session expired': const auth.AuthSessionExpired(),
    'check failed': const auth.AuthCheckFailed(
      ServerFailure('Server Error', statusCode: 500),
    ),
  };

  // state → (trang → trang đích).
  const table = <String, Map<String, String?>>{
    // Hết phiên được xét đầu tiên: ở đâu cũng về trang báo hết phiên.
    'session expired': {
      '/': '/session-expired',
      '/login': '/session-expired',
      '/session-expired': null,
      '/profile': '/session-expired',
    },
    // Chưa đăng nhập: chỉ được ở /login (kể cả từ trang hết phiên).
    'initial': {
      '/': '/login',
      '/login': null,
      '/session-expired': '/login',
      '/profile': '/login',
    },
    'login failed': {
      '/': '/login',
      '/login': null,
      '/session-expired': '/login',
      '/profile': '/login',
    },
    // Đã đăng nhập: rời login / hết phiên về trang chủ, trang khác thì ở lại.
    'logged in': {
      '/': null,
      '/login': '/',
      '/session-expired': '/',
      '/profile': null,
    },
    // Kiểm tra phiên lỗi tạm thời: giữ ở splash (/) để thử lại, không về Login.
    'check failed': {
      '/': null,
      '/login': '/',
      '/session-expired': '/',
      '/profile': '/',
    },
    // Đang xử lý: không điều hướng, tránh nháy trang.
    'loading': {
      '/': null,
      '/login': null,
      '/session-expired': null,
      '/profile': null,
    },
  };

  for (final MapEntry(key: stateName, value: row) in table.entries) {
    group(stateName, () {
      for (final MapEntry(key: location, value: target) in row.entries) {
        test(
          'on $location ${target == null ? 'stays' : 'goes to $target'}',
          () {
            expect(authRedirect(states[stateName]!, location), target);
          },
        );
      }
    });
  }
}
