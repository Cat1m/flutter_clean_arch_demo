import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';
import 'package:reqres_in/src/core/auth/token_refresher.dart';
import 'package:reqres_in/src/core/logging/app_logger.dart';
import 'package:reqres_in/src/features/auth/data/datasources/auth_refresh_client.dart';
import 'package:reqres_in/src/features/auth/data/models/auth_models.dart';

/// [TokenRefresher] theo API refresh của DummyJSON (`POST /auth/refresh`).
@LazySingleton(as: TokenRefresher)
class AuthTokenRefresher implements TokenRefresher {
  AuthTokenRefresher(this._client);

  final AuthRefreshClient _client;

  /// Status của endpoint refresh nghĩa là refresh token không còn dùng được.
  static const _rejectedCodes = {400, 401, 403};

  @override
  Future<RefreshResult> refresh(String refreshToken) async {
    try {
      final response = await _client.refresh(
        RefreshRequest(refreshToken: refreshToken),
      );
      // Thiếu accessToken: không có token để dùng → coi như bị từ chối.
      final accessToken = response.accessToken;
      if (accessToken == null || accessToken.isEmpty) {
        AppLogger.error(
          'Refresh response has no accessToken',
          tag: 'AuthTokenRefresher',
        );
        return const RefreshRejected();
      }
      return RefreshSucceeded(
        accessToken: accessToken,
        refreshToken: response.refreshToken,
      );
    } on DioException catch (e) {
      if (_rejectedCodes.contains(e.response?.statusCode)) {
        return const RefreshRejected();
      }
      return RefreshUnavailable(e);
    }
  }
}
