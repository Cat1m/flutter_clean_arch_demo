// lib/core/network/error_interceptor.dart

import 'dart:io';

import 'package:dio/dio.dart';

import 'package:reqres_in/src/core/error/error_event.dart';
import 'package:reqres_in/src/core/error/error_event_service.dart';
import 'package:reqres_in/src/core/error/error_policy.dart';
import 'package:reqres_in/src/core/logging/app_logger.dart';
import 'package:reqres_in/src/core/network/network.dart';
import 'package:retrofit/retrofit.dart' show Extra;

/// Key trong `RequestOptions.extra`: `false` = lỗi của request này không lên
/// Error Bus (xem [localErrors]).
const errorBusExtraKey = 'error_bus';

/// Endpoint mà màn hình đã có UI lỗi riêng: lỗi không lên Error Bus, tránh
/// báo 2 lần. [AuthFailure] vẫn lên bus vì hết phiên phải về Login.
const localErrors = Extra({errorBusExtraKey: false});

class ErrorInterceptor extends Interceptor {
  // Config keys
  final NetworkService? _networkService;
  final ErrorEventService? _errorEventService;
  final List<int> authFailureStatusCodes;
  final List<String> messageKeys;
  final List<String> errorCodeKeys;

  ErrorInterceptor({
    NetworkService? networkService,
    ErrorEventService? errorEventService,
    // Chỉ 401 (phiên hết hạn) là AuthFailure fatal. 403 là thiếu quyền với
    // một tài nguyên, phiên vẫn hợp lệ → ServerFailure để cubit tự xử lý.
    this.authFailureStatusCodes = const [401],
    this.messageKeys = const ['message', 'error', 'description', 'detail'],
    this.errorCodeKeys = const ['code', 'error_code', 'errorCode'],
  }) : _networkService = networkService,
       _errorEventService = errorEventService;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    // Đang offline → reject ngay, tránh chờ timeout vô ích. Chặn có thời hạn:
    // NetworkService định kỳ cho 1 request đi thử để app tự phục hồi.
    final networkService = _networkService;
    if (networkService != null && !networkService.allowRequest()) {
      AppLogger.debug(
        '⏭️ Fast-fail: device offline — ${options.method} ${options.uri}',
        tag: 'ErrorInterceptor',
      );
      final error = DioException(
        requestOptions: options,
        error: ConnectionFailure.noInternet,
        type: DioExceptionType.connectionError,
      );
      return handler.reject(error);
    }
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    // Request thành công = chắc chắn online
    _networkService?.reportConnectionSuccess();
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    // Convert DioException -> Failure
    final Failure failure = switch (err.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout => ConnectionFailure.timeout,

      DioExceptionType.connectionError => ConnectionFailure.noInternet,

      DioExceptionType.badResponse => _handleBadResponse(err.response),

      DioExceptionType.cancel => const CancelledFailure(),

      DioExceptionType.badCertificate => const CertificateFailure(
        'Bad Certificate',
      ),

      // Khi mobile data bật nhưng không có internet thực tế,
      // Dio wrap SocketException thành DioExceptionType.unknown
      // (vì OS báo network interface vẫn UP).
      // → Cần kiểm tra err.error bên trong để phân loại chính xác.
      DioExceptionType.unknown => _handleUnknownError(err),
    };

    // Đồng bộ trạng thái mạng khi không kết nối được. Timeout không tính:
    // server chậm không có nghĩa là thiết bị mất mạng.
    if (failure case ConnectionFailure(kind: ConnectionIssue.offline)) {
      _networkService?.reportConnectionFailure();
    }

    // Auto-emit cross-cutting errors lên Error Bus. Lần thử bên trong vòng
    // retry thì không: RetryInterceptor chỉ cho lỗi cuối cùng đi ra.
    if (err.requestOptions.extra[retryAttemptExtraKey] != true) {
      _maybeEmitToErrorBus(failure, err.requestOptions);
    }

    // Reject với error mới là Failure
    final newErr = DioException(
      requestOptions: err.requestOptions,
      error: failure,
      type: err.type,
      response: err.response,
      stackTrace: err.stackTrace,
    );

    return handler.reject(newErr);
  }

  Failure _handleBadResponse(Response? response) {
    final int statusCode = response?.statusCode ?? 0;
    final dynamic data = response?.data;

    // 1. Check Auth Failure
    if (authFailureStatusCodes.contains(statusCode)) {
      return AuthFailure('Unauthorized ($statusCode)', statusCode: statusCode);
    }

    // 2. Extract Server Error Message
    String message = 'Server Error ($statusCode)';
    String? errorCode;

    if (data is Map<String, dynamic>) {
      message = _extractFirstValue(data, messageKeys) ?? message;
      errorCode = _extractFirstValue(data, errorCodeKeys);
    } else if (data is String && _isShortPlainText(response!, data)) {
      message = data;
    }

    return ServerFailure(message, statusCode: statusCode, errorCode: errorCode);
  }

  /// Body chuỗi chỉ được làm message khi là text/plain ngắn. Trang lỗi HTML
  /// của proxy (nginx 502/504...) hay chuỗi dài không được hiện cho user.
  bool _isShortPlainText(Response<dynamic> response, String body) {
    final contentType = response.headers.value(Headers.contentTypeHeader);
    return (contentType?.startsWith('text/plain') ?? false) &&
        body.trim().isNotEmpty &&
        body.length <= _maxPlainTextMessageLength;
  }

  static const _maxPlainTextMessageLength = 200;

  /// Phân loại lỗi [DioExceptionType.unknown].
  ///
  /// Khi mobile data bật nhưng không có internet thực tế, Dio vẫn cố gửi
  /// request (vì OS báo interface UP). Kết quả:
  /// - [SocketException]: TCP connection fail (Network unreachable, Connection refused)
  /// - [HandshakeException]: TCP OK nhưng TLS handshake fail (packets mất giữa chừng)
  /// - [HttpException]: Connection reset sau khi HTTP bắt đầu
  ///
  /// Tất cả đều kế thừa [IOException], và Dio đã handle [badCertificate]
  /// riêng → nên check [IOException] an toàn, cover mọi case network.
  Failure _handleUnknownError(DioException err) {
    final error = err.error;

    // Debug log để xem chính xác error type
    AppLogger.debug(
      '🔍 Unknown error details:\n'
      '   runtimeType: ${error.runtimeType}\n'
      '   error: $error\n'
      '   message: ${err.message}',
      tag: 'ErrorInterceptor',
    );

    // HandshakeException chứa "CERTIFICATE" → lỗi certificate, không phải mạng.
    // Khi badCertificateCallback trả false, HttpClient throw HandshakeException
    // với osError chứa "CERTIFICATE_VERIFY_FAILED" — Dio wrap thành unknown.
    // Dùng toString() vì certificate info nằm trong osError, không phải message.
    if (error is HandshakeException &&
        error.toString().toUpperCase().contains('CERTIFICATE')) {
      return const CertificateFailure('Bad Certificate');
    }

    // IOException bao gồm: SocketException, HandshakeException (non-cert),
    // HttpException, TlsException — tất cả đều là lỗi kết nối.
    if (error is IOException) {
      return ConnectionFailure.noInternet;
    }

    return UnknownFailure(
      'Unknown Error: ${err.message ?? "No details"}',
      errorObject: error,
    );
  }

  /// Auto-emit cross-cutting errors lên Error Bus theo [severityFor].
  ///
  /// Request gắn [localErrors] không emit, trừ [AuthFailure]: hết phiên phải
  /// về Login dù màn hình có UI lỗi riêng.
  void _maybeEmitToErrorBus(Failure failure, RequestOptions options) {
    final errorEventService = _errorEventService;
    if (errorEventService == null) return;

    final optedOut = options.extra[errorBusExtraKey] == false;
    if (optedOut && failure is! AuthFailure) return;

    final severity = severityFor(failure);
    if (severity != null) {
      errorEventService.emit(
        ErrorEvent(
          failure: failure,
          severity: severity,
          source: 'ErrorInterceptor',
        ),
      );
    }
  }

  // ✅ REFACTOR: Sử dụng Dart 3 Pattern Matching
  // Thay vì check null thủ công, ta dùng case check + guard clause
  String? _extractFirstValue(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      // Nếu data[key] khác null (gán vào val) VÀ val convert string không rỗng
      // List (vd lỗi validation kiểu NestJS) → nối lại thay vì "[a, b]".
      final text = switch (data[key]) {
        final List<dynamic> items => items.join(', '),
        final Object value => value.toString(),
        null => '',
      };
      if (text.trim().isNotEmpty) return text;
    }
    return null;
  }
}
