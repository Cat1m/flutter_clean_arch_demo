import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:reqres_in/src/core/auth/interceptors/token_interceptor.dart';
import 'package:reqres_in/src/core/auth/token_refresher.dart';
import 'package:reqres_in/src/core/error/error_event.dart';
import 'package:reqres_in/src/core/error/error_event_service.dart';
import 'package:reqres_in/src/core/storage/secure_storage_service.dart';

import '../../../helpers/fake_server.dart';

class _MockStorage extends Mock implements SecureStorageService {}

/// TokenRefresher giả: trả kết quả soạn sẵn và đếm số lần được gọi.
class _FakeRefresher implements TokenRefresher {
  Future<RefreshResult> Function() answer = () async =>
      const RefreshSucceeded(accessToken: 'access-2');
  int calls = 0;

  @override
  Future<RefreshResult> refresh(String refreshToken) {
    calls++;
    return answer();
  }
}

class _Handler extends ErrorInterceptorHandler {
  Response<dynamic>? resolved;
  DioException? passedOn;

  @override
  void resolve(Response<dynamic> response) => resolved = response;

  @override
  void next(DioException err) => passedOn = err;
}

/// Luồng 401 → refresh → retry: chỉ logout khi refresh bị từ chối;
/// các lỗi khác giữ phiên và chuyển lỗi thật đi tiếp.
void main() {
  late _MockStorage storage;
  late ErrorEventService errorBus;
  late List<ErrorEvent> events;
  late _FakeRefresher refresher;
  late FakeServer server;
  late TokenInterceptor interceptor;

  setUp(() {
    storage = _MockStorage();
    when(() => storage.getRefreshToken()).thenAnswer((_) async => 'refresh-1');
    when(() => storage.saveUserToken(any())).thenAnswer((_) async {});
    when(() => storage.saveRefreshToken(any())).thenAnswer((_) async {});

    errorBus = ErrorEventService();
    events = [];
    errorBus.errorStream.listen(events.add);

    refresher = _FakeRefresher();
    server = FakeServer();
    final bareDio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = server;
    interceptor = TokenInterceptor(storage, errorBus, refresher, bareDio);
  });

  tearDown(() => errorBus.dispose());

  /// Request /auth/me vừa bị server trả 401.
  DioException unauthorized() {
    final options = RequestOptions(
      baseUrl: 'https://api.test',
      path: '/auth/me',
    );
    return DioException(
      requestOptions: options,
      response: Response(requestOptions: options, statusCode: 401),
      type: DioExceptionType.badResponse,
    );
  }

  Future<_Handler> handle401() async {
    final handler = _Handler();
    await interceptor.onError(unauthorized(), handler);
    await Future<void>.delayed(Duration.zero); // cho errorBus phát event
    return handler;
  }

  test(
    'successful refresh retries the original request with the new token',
    () async {
      refresher.answer = () async => const RefreshSucceeded(
        accessToken: 'access-2',
        refreshToken: 'refresh-2',
      );
      server.reply('/auth/me', 200, {'id': 1});

      final handler = await handle401();

      expect(handler.resolved?.statusCode, 200);
      expect(server.requests.last.headers['Authorization'], 'Bearer access-2');
      verify(() => storage.saveUserToken('access-2')).called(1);
      verify(() => storage.saveRefreshToken('refresh-2')).called(1);
      expect(events, isEmpty);
    },
  );

  test('refresh without a rotated refresh token keeps the old one', () async {
    server.reply('/auth/me', 200, {'id': 1});

    await handle401();

    verify(() => storage.saveUserToken('access-2')).called(1);
    verifyNever(() => storage.saveRefreshToken(any()));
  });

  test(
    'retried request failing with 500 passes the 500 on and keeps the session',
    () async {
      server.reply('/auth/me', 500, {'message': 'boom'});

      final handler = await handle401();

      expect(handler.passedOn?.response?.statusCode, 500);
      expect(events, isEmpty, reason: 'lỗi server không phải hết phiên');
    },
  );

  test('rejected refresh expires the session without retrying', () async {
    refresher.answer = () async => const RefreshRejected();

    final handler = await handle401();

    expect(handler.passedOn?.response?.statusCode, 401);
    expect(
      server.count('/auth/me'),
      0,
      reason: 'không retry với "Bearer null"',
    );
    expect(events, hasLength(1));
  });

  test('refresh failing with a connection error keeps the session', () async {
    refresher.answer = () async => RefreshUnavailable(
      DioException.connectionError(
        requestOptions: RequestOptions(path: '/auth/refresh'),
        reason: 'network unreachable',
      ),
    );

    final handler = await handle401();

    expect(handler.passedOn?.type, DioExceptionType.connectionError);
    expect(handler.passedOn?.requestOptions.path, '/auth/me');
    expect(events, isEmpty, reason: 'mất mạng không phải hết phiên');
  });

  test('refresher throwing still completes the request', () async {
    refresher.answer = () async => throw StateError('broken refresher');

    final handler = await handle401();

    expect(handler.passedOn?.response?.statusCode, 401);
  });
}
