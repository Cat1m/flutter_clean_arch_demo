import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';
import 'package:reqres_in/src/core/error/error_event.dart';
import 'package:reqres_in/src/core/error/error_event_service.dart';
import 'package:reqres_in/src/core/error/error_severity.dart';
import 'package:reqres_in/src/core/logging/app_logger.dart';
import 'package:reqres_in/src/core/network/failures.dart';
import 'package:reqres_in/src/core/storage/secure_storage_service.dart';

/// Interceptor chuyên xử lý việc Refresh Token khi gặp lỗi 401.
/// Nó hoạt động độc lập với Dio chính (của các Retrofit client) để tránh vòng lặp phụ thuộc.
@lazySingleton
class TokenInterceptor extends QueuedInterceptor {
  final SecureStorageService _storageService;
  final ErrorEventService _errorEventService;

  /// Dio không interceptor: gọi refresh và retry không lọt lại vào chính
  /// TokenInterceptor (tránh vòng lặp), nhưng giữ timeout + certificate.
  final Dio _bareDio;

  TokenInterceptor(
    this._storageService,
    this._errorEventService,
    @Named('bare') this._bareDio,
  );

  /// Status của lời gọi refresh nghĩa là refresh token không còn dùng được.
  static const _refreshRejectedCodes = {400, 401, 403};

  /// Gặp 401 thì refresh rồi retry request gốc.
  ///
  /// Chỉ báo hết phiên khi chính lời gọi refresh bị từ chối hoặc không trả
  /// accessToken. Mất mạng, 5xx, hay request retry lỗi thì giữ phiên và
  /// chuyển lỗi thật đi tiếp để ErrorInterceptor phân loại.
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

    final refreshToken = await _storageService.getRefreshToken();

    // 1. Không có refresh token → hết phiên
    if (refreshToken == null) {
      _notifySessionExpired();
      return handler.next(err);
    }

    // 2. Gọi API Refresh (Hardcode path '/auth/refresh' vì đây là logic cốt lõi của Auth)
    AppLogger.debug('🔄 Refreshing token...', tag: 'TokenInterceptor');
    final Response<dynamic> response;
    try {
      response = await _bareDio.post<dynamic>(
        '/auth/refresh',
        data: {'refreshToken': refreshToken},
      );
    } on DioException catch (e) {
      if (_refreshRejectedCodes.contains(e.response?.statusCode)) {
        _notifySessionExpired();
        return handler.next(err);
      }
      // Mất mạng / server lỗi: phiên có thể vẫn còn, user thử lại sau.
      AppLogger.error('❌ Refresh Failed', tag: 'TokenInterceptor', error: e);
      return handler.next(e.copyWith(requestOptions: err.requestOptions));
    }

    // 3. Parse kết quả: thiếu accessToken thì không retry với "Bearer null"
    final String newAccessToken;
    switch (response.data) {
      case {'accessToken': final String token} when token.isNotEmpty:
        newAccessToken = token;
      default:
        AppLogger.error(
          '❌ Refresh response has no accessToken',
          tag: 'TokenInterceptor',
        );
        _notifySessionExpired();
        return handler.next(err);
    }

    // 4. Lưu lại vào Storage
    await _storageService.saveUserToken(newAccessToken);
    if (response.data case {'refreshToken': final String newRefreshToken}) {
      await _storageService.saveRefreshToken(newRefreshToken);
    }

    // 5. Retry lại request gốc với token mới. Retry lỗi (vd 500) là lỗi của
    // request đó, không phải hết phiên → chuyển đi tiếp.
    AppLogger.debug(
      '✅ Refresh Success! Retrying original request...',
      tag: 'TokenInterceptor',
    );
    final opts = err.requestOptions;
    opts.headers['Authorization'] = 'Bearer $newAccessToken';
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
