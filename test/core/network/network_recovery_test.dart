import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:reqres_in/src/core/network/error_interceptor.dart';
import 'package:reqres_in/src/core/network/network_service.dart';

class _MockConnectivity extends Mock implements Connectivity {}

/// Kịch bản mất mạng rồi có lại: app phải tự phục hồi mà không cần user
/// tắt/bật WiFi (circuit breaker closed → open → half-open → closed).
void main() {
  late _MockConnectivity connectivity;
  late StreamController<List<ConnectivityResult>> transport;
  late DateTime now;
  late NetworkService networkService;
  late ErrorInterceptor interceptor;

  setUp(() async {
    connectivity = _MockConnectivity();
    transport = StreamController<List<ConnectivityResult>>.broadcast();
    when(
      () => connectivity.checkConnectivity(),
    ).thenAnswer((_) async => [ConnectivityResult.wifi]);
    when(
      () => connectivity.onConnectivityChanged,
    ).thenAnswer((_) => transport.stream);

    now = DateTime(2026, 12, 5, 9);
    networkService = NetworkService.withClock(connectivity, clock: () => now);
    interceptor = ErrorInterceptor(networkService: networkService);
    // Cho checkConnectivity() ban đầu chạy xong.
    await Future<void>.delayed(Duration.zero);
  });

  tearDown(() async {
    networkService.dispose();
    await transport.close();
  });

  RequestOptions options() => RequestOptions(path: '/quotes/random');

  void failWith(DioExceptionType type) => interceptor.onError(
    DioException(requestOptions: options(), type: type),
    _ErrorHandler(),
  );

  /// Gửi một request qua onRequest, trả true nếu request được đi tiếp.
  bool send() {
    final handler = _RequestHandler();
    interceptor.onRequest(options(), handler);
    return handler.passed;
  }

  test('timeout does not mark the device offline', () {
    failWith(DioExceptionType.receiveTimeout);

    expect(networkService.lastKnownStatus, isTrue);
    expect(send(), isTrue);
  });

  test('connection error fast-fails requests within the open window', () {
    failWith(DioExceptionType.connectionError);

    now = now.add(const Duration(seconds: 2));
    expect(send(), isFalse);
  });

  test('first request after the window passes through (half-open)', () {
    failWith(DioExceptionType.connectionError);

    now = now.add(const Duration(seconds: 6));
    expect(send(), isTrue);
  });

  test('only one probe passes while half-open', () {
    failWith(DioExceptionType.connectionError);

    now = now.add(const Duration(seconds: 6));
    expect(send(), isTrue, reason: 'probe');
    expect(send(), isFalse, reason: 'các request khác chờ kết quả probe');
  });

  test('successful half-open request closes the circuit', () {
    failWith(DioExceptionType.connectionError);
    now = now.add(const Duration(seconds: 6));
    expect(send(), isTrue);

    interceptor.onResponse(
      Response(requestOptions: options(), statusCode: 200),
      _ResponseHandler(),
    );

    expect(networkService.lastKnownStatus, isTrue);
    expect(send(), isTrue);
    expect(send(), isTrue);
  });

  test('failed probe re-opens the circuit for another window', () {
    failWith(DioExceptionType.connectionError);
    now = now.add(const Duration(seconds: 6));
    expect(send(), isTrue);

    failWith(DioExceptionType.connectionError);
    now = now.add(const Duration(seconds: 2));
    expect(send(), isFalse);
  });

  test(
    'transport none fast-fails until connectivity reports a network',
    () async {
      transport.add([ConnectivityResult.none]);
      await Future<void>.delayed(Duration.zero);

      now = now.add(const Duration(minutes: 1));
      expect(send(), isFalse, reason: 'không có WiFi/4G thì chắc chắn offline');

      transport.add([ConnectivityResult.mobile]);
      await Future<void>.delayed(Duration.zero);
      expect(send(), isTrue);
    },
  );
}

class _RequestHandler extends RequestInterceptorHandler {
  bool passed = false;

  @override
  void next(RequestOptions requestOptions) => passed = true;

  @override
  void reject(
    DioException error, [
    bool callFollowingErrorInterceptor = false,
  ]) {}
}

class _ResponseHandler extends ResponseInterceptorHandler {
  @override
  void next(Response<dynamic> response) {}
}

class _ErrorHandler extends ErrorInterceptorHandler {
  @override
  void reject(DioException error) {}
}
