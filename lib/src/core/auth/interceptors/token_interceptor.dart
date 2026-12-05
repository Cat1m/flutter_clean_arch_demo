import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';
import 'package:reqres_in/src/core/auth/token_refresher.dart';
import 'package:reqres_in/src/core/error/error_event.dart';
import 'package:reqres_in/src/core/error/error_event_service.dart';
import 'package:reqres_in/src/core/error/error_severity.dart';
import 'package:reqres_in/src/core/logging/app_logger.dart';
import 'package:reqres_in/src/core/network/failures.dart';
import 'package:reqres_in/src/core/storage/secure_storage_service.dart';

/// Interceptor chuyên xử lý việc Refresh Token khi gặp lỗi 401.
///
/// Không biết gì về API refresh của backend: việc đó nằm ở [TokenRefresher]
/// (feature auth cài đặt). Ở đây chỉ còn phần chung: lưu token, retry, báo hết phiên.
@lazySingleton
class TokenInterceptor extends QueuedInterceptor {
  final SecureStorageService _storageService;
  final ErrorEventService _errorEventService;
  final TokenRefresher _tokenRefresher;

  /// Dio không interceptor để retry request gốc: không lọt lại vào chính
  /// TokenInterceptor (tránh vòng lặp), nhưng giữ timeout + certificate.
  final Dio _bareDio;

  /// Refresh token server vừa từ chối: các 401 đang xếp hàng sau đó không gọi
  /// refresh lại với chính token này. Đăng nhập lại sẽ có refresh token khác.
  String? _rejectedRefreshToken;

  TokenInterceptor(
    this._storageService,
    this._errorEventService,
    this._tokenRefresher,
    @Named('bare') this._bareDio,
  );

  /// Gặp 401 thì refresh rồi retry request gốc.
  ///
  /// Chỉ báo hết phiên khi refresh bị từ chối ([RefreshRejected]). Mất mạng,
  /// 5xx, hay request retry lỗi thì giữ phiên và chuyển lỗi thật đi tiếp để
  /// ErrorInterceptor phân loại.
  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    // Các lỗi khác (404, 500...) cho đi qua
    if (err.response?.statusCode != 401) return handler.next(err);

    AppLogger.debug(
      '🔒 Detected 401 Error. Checking refresh token...',
      tag: 'TokenInterceptor',
    );

    // 1. Token đã được làm mới trong lúc request này xếp hàng (QueuedInterceptor
    // xử lý lỗi lần lượt) → retry với token mới, không refresh lần nữa.
    final currentToken = await _storageService.getUserToken();
    final sentHeader = err.requestOptions.headers['Authorization'];
    if (currentToken != null &&
        sentHeader != null &&
        sentHeader != 'Bearer $currentToken') {
      return _retry(err, handler, currentToken);
    }

    final refreshToken = await _storageService.getRefreshToken();

    // 2. Không có refresh token → hết phiên
    if (refreshToken == null) {
      _notifySessionExpired();
      return handler.next(err);
    }

    // 3. Refresh token này vừa bị từ chối cho một request trước → đã báo hết
    // phiên rồi, không gọi lại server.
    if (refreshToken == _rejectedRefreshToken) return handler.next(err);

    // 4. Gọi refresh qua TokenRefresher (feature auth cài đặt)
    AppLogger.debug('🔄 Refreshing token...', tag: 'TokenInterceptor');
    final RefreshResult result;
    try {
      result = await _tokenRefresher.refresh(refreshToken);
    } catch (e, st) {
      // Implementation vi phạm hợp đồng (ném lỗi thay vì trả RefreshResult).
      // Vẫn phải gọi handler, nếu không request gốc treo mãi.
      AppLogger.error(
        '❌ TokenRefresher threw',
        tag: 'TokenInterceptor',
        error: e,
        stackTrace: st,
      );
      return handler.next(err);
    }

    final String newAccessToken;
    switch (result) {
      case RefreshRejected():
        _rejectedRefreshToken = refreshToken;
        _notifySessionExpired();
        return handler.next(err);
      case RefreshUnavailable(:final error):
        // Mất mạng / server lỗi: phiên có thể vẫn còn, user thử lại sau.
        AppLogger.error(
          '❌ Refresh Failed',
          tag: 'TokenInterceptor',
          error: error,
        );
        return handler.next(error.copyWith(requestOptions: err.requestOptions));
      case RefreshSucceeded(:final accessToken, refreshToken: final rotated):
        // 5. Lưu lại vào Storage
        newAccessToken = accessToken;
        await _storageService.saveUserToken(accessToken);
        if (rotated != null) await _storageService.saveRefreshToken(rotated);
    }

    AppLogger.debug(
      '✅ Refresh Success! Retrying original request...',
      tag: 'TokenInterceptor',
    );
    return _retry(err, handler, newAccessToken);
  }

  /// Retry request gốc với [accessToken]. Retry lỗi (vd 500) là lỗi của
  /// request đó, không phải hết phiên → chuyển đi tiếp.
  Future<void> _retry(
    DioException err,
    ErrorInterceptorHandler handler,
    String accessToken,
  ) async {
    final opts = err.requestOptions;
    opts.headers['Authorization'] = 'Bearer $accessToken';
    try {
      return handler.resolve(await _bareDio.fetch<dynamic>(opts));
    } on DioException catch (e) {
      return handler.next(e);
    }
  }

  /// Emit fatal AuthFailure lên Error Bus.
  /// LoginCubit listen event này → emit AuthSessionExpired → GoRouter redirect.
  void _notifySessionExpired() {
    _errorEventService.emit(
      ErrorEvent(
        failure: AuthFailure.tokenExpired,
        severity: ErrorSeverity.fatal,
        source: 'TokenInterceptor',
      ),
    );
  }
}
