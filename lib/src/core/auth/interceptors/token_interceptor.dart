import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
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

  /// Refresh gặp lỗi server (có response, vd 500) liên tiếp bấy nhiêu lần thì
  /// coi như phiên hết: không để user kẹt vòng 401 → refresh 500 mãi.
  @visibleForTesting
  static const maxServerFailures = 3;

  /// Sau một lần refresh lỗi server, các 401 trong khoảng này không gọi
  /// refresh lại (và không bị tính thêm): một đợt 401 chỉ tính là một lần.
  @visibleForTesting
  static const serverFailureCooldown = Duration(seconds: 10);

  /// Refresh token đang gặp lỗi server và số lần liên tiếp. Đổi refresh token
  /// (đăng nhập lại) hay refresh thành công thì đếm lại từ đầu.
  String? _failingRefreshToken;
  int _serverFailures = 0;

  /// Trước mốc này không gọi refresh với [_failingRefreshToken].
  DateTime? _refreshBlockedUntil;

  /// Lỗi refresh gần nhất: trong cooldown chuyển lỗi này đi thay cho 401, vì
  /// ErrorInterceptor coi mọi 401 là hết phiên.
  DioException? _lastServerError;

  /// Nguồn thời gian, thay được trong test để không phải chờ thật.
  final DateTime Function() _clock;

  TokenInterceptor(
    SecureStorageService storageService,
    ErrorEventService errorEventService,
    TokenRefresher tokenRefresher,
    @Named('bare') Dio bareDio,
  ) : this.withClock(
        storageService,
        errorEventService,
        tokenRefresher,
        bareDio,
      );

  @visibleForTesting
  TokenInterceptor.withClock(
    this._storageService,
    this._errorEventService,
    this._tokenRefresher,
    this._bareDio, {
    DateTime Function() clock = DateTime.now,
  }) : _clock = clock;

  /// Gặp 401 thì refresh rồi retry request gốc.
  ///
  /// Báo hết phiên khi refresh bị từ chối ([RefreshRejected]), hoặc khi refresh
  /// gặp lỗi server [maxServerFailures] lần liên tiếp. Mất mạng, lỗi server lẻ
  /// tẻ, hay request retry lỗi thì giữ phiên và chuyển lỗi thật đi tiếp để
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

    // 3b. Refresh token này vừa gặp lỗi server: chờ hết cooldown mới thử lại.
    final blockedUntil = _refreshBlockedUntil;
    final lastError = _lastServerError;
    if (refreshToken == _failingRefreshToken &&
        blockedUntil != null &&
        lastError != null &&
        _clock().isBefore(blockedUntil)) {
      return handler.next(
        lastError.copyWith(requestOptions: err.requestOptions),
      );
    }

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
        return _expireSession(err, handler, refreshToken);
      case RefreshUnavailable(:final error):
        // Mất mạng / server lỗi: phiên có thể vẫn còn, user thử lại sau.
        AppLogger.error(
          '❌ Refresh Failed',
          tag: 'TokenInterceptor',
          error: error,
        );
        // Server có trả lời (vd 500) mà lặp lại mãi thì user kẹt: tới giới
        // hạn thì kết thúc phiên. Mất mạng (không response) không tính.
        if (error.response != null &&
            _recordServerFailure(refreshToken, error) >= maxServerFailures) {
          return _expireSession(err, handler, refreshToken);
        }
        return handler.next(error.copyWith(requestOptions: err.requestOptions));
      case RefreshSucceeded(:final accessToken, refreshToken: final rotated):
        // 5. Lưu lại vào Storage
        _failingRefreshToken = null;
        _serverFailures = 0;
        _refreshBlockedUntil = null;
        _lastServerError = null;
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

  /// Đếm một lần refresh lỗi server cho [refreshToken] và chặn refresh trong
  /// [serverFailureCooldown]. Trả số lần liên tiếp đến giờ.
  int _recordServerFailure(String refreshToken, DioException error) {
    if (refreshToken != _failingRefreshToken) {
      _failingRefreshToken = refreshToken;
      _serverFailures = 0;
    }
    _refreshBlockedUntil = _clock().add(serverFailureCooldown);
    _lastServerError = error;
    return ++_serverFailures;
  }

  /// Phiên đã hết với [refreshToken]: nhớ lại để các 401 sau không gọi refresh
  /// nữa, báo Error Bus, chuyển lỗi gốc đi tiếp.
  void _expireSession(
    DioException err,
    ErrorInterceptorHandler handler,
    String refreshToken,
  ) {
    _rejectedRefreshToken = refreshToken;
    _notifySessionExpired();
    handler.next(err);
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
