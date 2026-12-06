import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reqres_in/src/core/error/error_event.dart';
import 'package:reqres_in/src/core/error/error_event_service.dart';
import 'package:reqres_in/src/core/error/error_severity.dart';
import 'package:reqres_in/src/core/network/error_interceptor.dart';
import 'package:reqres_in/src/core/network/failures.dart';

void main() {
  late ErrorEventService errorEventService;
  late ErrorInterceptor interceptor;

  setUp(() {
    errorEventService = ErrorEventService();
    interceptor = ErrorInterceptor(errorEventService: errorEventService);
  });

  tearDown(() {
    errorEventService.dispose();
  });

  RequestOptions options() => RequestOptions(path: '/test');

  group('ErrorInterceptor auto-emit', () {
    test('ServerFailure 500 → emit critical lên Error Bus', () async {
      final completer = Completer<ErrorEvent>();
      errorEventService.errorStream.listen(completer.complete);

      final handler = _MockErrorHandler();
      final err = DioException(
        requestOptions: options(),
        response: Response(
          requestOptions: options(),
          statusCode: 500,
          data: <String, dynamic>{'message': 'Internal Server Error'},
        ),
        type: DioExceptionType.badResponse,
      );

      interceptor.onError(err, handler);

      final event = await completer.future.timeout(const Duration(seconds: 1));

      expect(event.failure, isA<ServerFailure>());
      expect(event.severity, ErrorSeverity.critical);
      expect(event.source, 'ErrorInterceptor');
    });

    test('ServerFailure 503 → emit critical lên Error Bus', () async {
      final completer = Completer<ErrorEvent>();
      errorEventService.errorStream.listen(completer.complete);

      final handler = _MockErrorHandler();
      final err = DioException(
        requestOptions: options(),
        response: Response(
          requestOptions: options(),
          statusCode: 503,
          data: <String, dynamic>{'message': 'Service Unavailable'},
        ),
        type: DioExceptionType.badResponse,
      );

      interceptor.onError(err, handler);

      final event = await completer.future.timeout(const Duration(seconds: 1));

      expect(event.failure, isA<ServerFailure>());
      expect((event.failure as ServerFailure).statusCode, 503);
      expect(event.severity, ErrorSeverity.critical);
    });

    test('ServerFailure 400 → KHÔNG emit (business error)', () async {
      ErrorEvent? captured;
      errorEventService.errorStream.listen((e) => captured = e);

      final handler = _MockErrorHandler();
      final err = DioException(
        requestOptions: options(),
        response: Response(
          requestOptions: options(),
          statusCode: 400,
          data: <String, dynamic>{'message': 'Bad Request'},
        ),
        type: DioExceptionType.badResponse,
      );

      interceptor.onError(err, handler);

      // Đợi 1 event loop để đảm bảo stream đã xử lý
      await Future<void>.delayed(Duration.zero);

      expect(captured, isNull);
    });

    test('AuthFailure 401 → emit fatal lên Error Bus', () async {
      final completer = Completer<ErrorEvent>();
      errorEventService.errorStream.listen(completer.complete);

      final handler = _MockErrorHandler();
      final err = DioException(
        requestOptions: options(),
        response: Response(requestOptions: options(), statusCode: 401),
        type: DioExceptionType.badResponse,
      );

      interceptor.onError(err, handler);

      final event = await completer.future.timeout(const Duration(seconds: 1));

      expect(event.failure, isA<AuthFailure>());
      expect(event.severity, ErrorSeverity.fatal);
    });

    test(
      '403 maps to ServerFailure and is not emitted to the error bus',
      () async {
        ErrorEvent? captured;
        errorEventService.errorStream.listen((e) => captured = e);

        final handler = _MockErrorHandler();
        final err = DioException(
          requestOptions: options(),
          response: Response(requestOptions: options(), statusCode: 403),
          type: DioExceptionType.badResponse,
        );

        interceptor.onError(err, handler);
        await Future<void>.delayed(Duration.zero);

        // 403 = thiếu quyền với một tài nguyên, phiên vẫn hợp lệ:
        // không được đá user ra login.
        expect(
          handler.rejectedError?.error,
          isA<ServerFailure>().having((f) => f.statusCode, 'statusCode', 403),
        );
        expect(captured, isNull);
      },
    );

    test('ConnectionFailure → emit warning lên Error Bus', () async {
      final completer = Completer<ErrorEvent>();
      errorEventService.errorStream.listen(completer.complete);

      final handler = _MockErrorHandler();
      final err = DioException(
        requestOptions: options(),
        type: DioExceptionType.connectionTimeout,
      );

      interceptor.onError(err, handler);

      final event = await completer.future.timeout(const Duration(seconds: 1));

      expect(event.failure, isA<ConnectionFailure>());
      expect(event.severity, ErrorSeverity.warning);
    });

    test('onError vẫn reject DioException như bình thường', () {
      final handler = _MockErrorHandler();
      final err = DioException(
        requestOptions: options(),
        response: Response(
          requestOptions: options(),
          statusCode: 500,
          data: <String, dynamic>{'message': 'Server Error'},
        ),
        type: DioExceptionType.badResponse,
      );

      interceptor.onError(err, handler);

      // Verify handler.reject was called
      expect(handler.rejected, isTrue);
      expect(handler.rejectedError?.error, isA<ServerFailure>());
    });

    test('không có ErrorEventService → không crash', () {
      final interceptorNoService = ErrorInterceptor();
      final handler = _MockErrorHandler();
      final err = DioException(
        requestOptions: options(),
        response: Response(
          requestOptions: options(),
          statusCode: 500,
          data: <String, dynamic>{'message': 'Server Error'},
        ),
        type: DioExceptionType.badResponse,
      );

      // Không throw
      interceptorNoService.onError(err, handler);
      expect(handler.rejected, isTrue);
    });
  });

  group('localErrors', () {
    /// Request của endpoint gắn `@localErrors`.
    RequestOptions localOptions() => RequestOptions(
      path: '/test',
      extra: <String, dynamic>{errorBusExtraKey: false},
    );

    test('localErrors: timeout không lên bus', () async {
      ErrorEvent? captured;
      errorEventService.errorStream.listen((e) => captured = e);

      final handler = _MockErrorHandler();
      interceptor.onError(
        DioException(
          requestOptions: localOptions(),
          type: DioExceptionType.receiveTimeout,
        ),
        handler,
      );
      await Future<void>.delayed(Duration.zero);

      // Cubit vẫn nhận Failure để hiện lỗi tại chỗ.
      expect(handler.rejectedError?.error, ConnectionFailure.timeout);
      expect(captured, isNull);
    });

    test('localErrors: 401 vẫn lên bus', () async {
      final completer = Completer<ErrorEvent>();
      errorEventService.errorStream.listen(completer.complete);

      interceptor.onError(
        DioException(
          requestOptions: localOptions(),
          response: Response(requestOptions: localOptions(), statusCode: 401),
          type: DioExceptionType.badResponse,
        ),
        _MockErrorHandler(),
      );

      // Hết phiên phải về Login dù màn nào gọi.
      final event = await completer.future.timeout(const Duration(seconds: 1));
      expect(event.failure, isA<AuthFailure>());
      expect(event.severity, ErrorSeverity.fatal);
    });
  });

  group('classification', () {
    /// Failure mà interceptor gắn vào DioException.
    Failure mapped(DioException err) {
      final handler = _MockErrorHandler();
      interceptor.onError(err, handler);
      return handler.rejectedError!.error! as Failure;
    }

    test('receive timeout maps to ConnectionFailure with timeout kind', () {
      final failure = mapped(
        DioException(
          requestOptions: options(),
          type: DioExceptionType.receiveTimeout,
        ),
      );

      expect(
        failure,
        isA<ConnectionFailure>().having(
          (f) => f.kind,
          'kind',
          ConnectionIssue.timeout,
        ),
      );
    });

    test('connection error maps to ConnectionFailure with offline kind', () {
      final failure = mapped(
        DioException(
          requestOptions: options(),
          type: DioExceptionType.connectionError,
        ),
      );

      expect(
        failure,
        isA<ConnectionFailure>().having(
          (f) => f.kind,
          'kind',
          ConnectionIssue.offline,
        ),
      );
    });

    test(
      'cancelled request maps to CancelledFailure and is not emitted',
      () async {
        ErrorEvent? captured;
        errorEventService.errorStream.listen((e) => captured = e);

        final failure = mapped(
          DioException(
            requestOptions: options(),
            type: DioExceptionType.cancel,
          ),
        );
        await Future<void>.delayed(Duration.zero);

        expect(failure, isA<CancelledFailure>());
        expect(
          captured,
          isNull,
          reason: 'huỷ request không phải lỗi để báo user',
        );
      },
    );

    /// Response lỗi [status] với [body] và Content-Type [contentType].
    DioException badResponse(int status, Object body, String contentType) =>
        DioException(
          requestOptions: options(),
          response: Response(
            requestOptions: options(),
            statusCode: status,
            data: body,
            headers: Headers.fromMap({
              Headers.contentTypeHeader: [contentType],
            }),
          ),
          type: DioExceptionType.badResponse,
        );

    test('HTML error page is not used as the message', () {
      final failure = mapped(
        badResponse(
          504,
          '<html><body><h1>504 Gateway Time-out</h1></body></html>',
          'text/html',
        ),
      );

      expect(failure.message, 'Server Error (504)');
    });

    test('short plain-text body is used as the message', () {
      final failure = mapped(
        badResponse(502, 'Upstream is down', 'text/plain'),
      );

      expect(failure.message, 'Upstream is down');
    });

    test('long plain-text body is not used as the message', () {
      final failure = mapped(badResponse(500, 'x' * 201, 'text/plain'));

      expect(failure.message, 'Server Error (500)');
    });

    test('list message is joined', () {
      final failure = mapped(
        badResponse(422, {
          'message': ['email sai', 'password ngắn'],
        }, 'application/json'),
      );

      expect(failure.message, 'email sai, password ngắn');
    });
  });
}

/// Minimal mock cho ErrorInterceptorHandler.
class _MockErrorHandler extends ErrorInterceptorHandler {
  bool rejected = false;
  DioException? rejectedError;

  @override
  void reject(DioException error) {
    rejected = true;
    rejectedError = error;
  }
}
