import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:reqres_in/src/core/auth/interceptors/token_interceptor.dart';
import 'package:reqres_in/src/core/auth/token_refresher.dart';
import 'package:reqres_in/src/core/error/error_event.dart';
import 'package:reqres_in/src/core/error/error_event_service.dart';
import 'package:reqres_in/src/core/error/error_severity.dart';
import 'package:reqres_in/src/core/network/error_interceptor.dart';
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
  late String? storedAccessToken;
  late String? storedRefreshToken;
  late DateTime now;

  setUp(() {
    storage = _MockStorage();
    storedAccessToken = 'access-1';
    storedRefreshToken = 'refresh-1';
    now = DateTime(2026, 12, 5, 22);
    when(
      () => storage.getUserToken(),
    ).thenAnswer((_) async => storedAccessToken);
    when(
      () => storage.getRefreshToken(),
    ).thenAnswer((_) async => storedRefreshToken);
    when(() => storage.saveUserToken(any())).thenAnswer((inv) async {
      storedAccessToken = inv.positionalArguments.single as String;
    });
    when(() => storage.saveRefreshToken(any())).thenAnswer((_) async {});

    errorBus = ErrorEventService();
    events = [];
    errorBus.errorStream.listen(events.add);

    refresher = _FakeRefresher();
    server = FakeServer();
    final bareDio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = server;
    interceptor = TokenInterceptor.withClock(
      storage,
      errorBus,
      refresher,
      bareDio,
      clock: () => now,
    );
  });

  tearDown(() => errorBus.dispose());

  /// Request /auth/me (gửi kèm [sentToken]) vừa bị server trả 401.
  DioException unauthorized({String sentToken = 'access-1'}) {
    final options = RequestOptions(
      baseUrl: 'https://api.test',
      path: '/auth/me',
      headers: {'Authorization': 'Bearer $sentToken'},
    );
    return DioException(
      requestOptions: options,
      response: Response(requestOptions: options, statusCode: 401),
      type: DioExceptionType.badResponse,
    );
  }

  Future<_Handler> handle401({String sentToken = 'access-1'}) async {
    final handler = _Handler();
    await interceptor.onError(unauthorized(sentToken: sentToken), handler);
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

  test(
    'repeated connection errors never expire the session or block refresh',
    () async {
      refresher.answer = () async => RefreshUnavailable(
        DioException.connectionError(
          requestOptions: RequestOptions(path: '/auth/refresh'),
          reason: 'network unreachable',
        ),
      );

      for (var i = 0; i < TokenInterceptor.maxServerFailures; i++) {
        await handle401();
      }

      expect(refresher.calls, TokenInterceptor.maxServerFailures);
      expect(events, isEmpty);
    },
  );

  group('refresh failing with a server error', () {
    /// Refresh gặp 500 (server có trả lời) — lỗi ta thấy với DummyJSON.
    void answerServerError() {
      final options = RequestOptions(path: '/auth/refresh');
      refresher.answer = () async => RefreshUnavailable(
        DioException.badResponse(
          statusCode: 500,
          requestOptions: options,
          response: Response(requestOptions: options, statusCode: 500),
        ),
      );
    }

    /// Lần thử sau, khi cooldown đã qua.
    void afterCooldown() =>
        now = now.add(TokenInterceptor.serverFailureCooldown * 1.1);

    test('keeps the session the first time', () async {
      answerServerError();

      final handler = await handle401();

      expect(handler.passedOn?.response?.statusCode, 500);
      expect(handler.passedOn?.requestOptions.path, '/auth/me');
      expect(events, isEmpty, reason: '1 lần 500 có thể chỉ là chập chờn');
    });

    test('queued 401s inside the cooldown do not call refresh again', () async {
      answerServerError();

      await handle401();
      final second = await handle401();

      expect(refresher.calls, 1);
      // Chuyển lỗi refresh (500), không phải 401: ErrorInterceptor coi mọi 401
      // là hết phiên, chuyển 401 đi là đăng xuất user sau 1 lần 500.
      expect(second.passedOn?.response?.statusCode, 500);
      expect(second.passedOn?.requestOptions.path, '/auth/me');
      expect(events, isEmpty, reason: '1 đợt 401 không được tính nhiều lần');
    });

    test('refresh is tried again after the cooldown', () async {
      answerServerError();

      await handle401();
      afterCooldown();
      await handle401();

      expect(refresher.calls, 2);
    });

    test('three server errors in a row expire the session', () async {
      answerServerError();

      for (var i = 0; i < TokenInterceptor.maxServerFailures; i++) {
        await handle401();
        afterCooldown();
      }
      final next = await handle401();

      expect(events, hasLength(1));
      expect(refresher.calls, TokenInterceptor.maxServerFailures);
      expect(next.passedOn?.response?.statusCode, 401);
    });

    test('a successful refresh resets the server error count', () async {
      server.reply('/auth/me', 200, {'id': 1});
      answerServerError();
      await handle401();
      afterCooldown();
      await handle401();
      afterCooldown();

      refresher.answer = () async =>
          const RefreshSucceeded(accessToken: 'access-2');
      await handle401();
      // Token mới cũng hết hạn: 401 kế tiếp lại phải đi refresh.
      storedAccessToken = 'access-1';

      answerServerError();
      for (var i = 0; i < TokenInterceptor.maxServerFailures - 1; i++) {
        afterCooldown();
        await handle401();
      }

      expect(events, isEmpty);
    });

    test(
      'a burst of 401s with refresh 500 does not reach the error bus as fatal',
      () async {
        // Chạy cùng ErrorInterceptor (thứ tự như app): lỗi bị lọt khi chỉ test
        // TokenInterceptor là 401 chuyển đi trong cooldown thành "hết phiên".
        server.reply('/auth/me', 401, {'message': 'Token Expired!'});
        server.reply('/quotes/random', 401, {'message': 'Token Expired!'});
        answerServerError();
        final fail = refresher.answer;
        refresher.answer = () async {
          // Request thứ hai kịp nhận 401 và xếp hàng sau lần refresh này.
          await Future<void>.delayed(const Duration(milliseconds: 20));
          return fail();
        };
        final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
          ..httpClientAdapter = server
          ..interceptors.addAll([
            interceptor,
            ErrorInterceptor(errorEventService: errorBus),
          ]);
        final oldToken = Options(headers: {'Authorization': 'Bearer access-1'});

        final results = await Future.wait(
          [
            dio.get<dynamic>('/auth/me', options: oldToken),
            dio.get<dynamic>('/quotes/random', options: oldToken),
          ].map((f) => f.then<Object?>((_) => null, onError: (Object e) => e)),
        );
        await Future<void>.delayed(Duration.zero);

        expect(results, everyElement(isA<DioException>()));
        expect(refresher.calls, 1);
        expect(events.where((e) => e.severity == ErrorSeverity.fatal), isEmpty);
      },
    );

    test('a new refresh token starts a fresh count', () async {
      answerServerError();
      for (var i = 0; i < TokenInterceptor.maxServerFailures - 1; i++) {
        await handle401();
        afterCooldown();
      }

      storedRefreshToken = 'refresh-2'; // vd đăng nhập lại
      await handle401();
      final next = await handle401(); // cùng thời điểm: refresh-2 đang cooldown

      expect(events, isEmpty);
      expect(refresher.calls, TokenInterceptor.maxServerFailures);
      expect(next.passedOn?.response?.statusCode, 500);
    });
  });

  test('refresher throwing still completes the request', () async {
    refresher.answer = () async => throw StateError('broken refresher');

    final handler = await handle401();

    expect(handler.passedOn?.response?.statusCode, 401);
  });

  group('several requests hit 401 together', () {
    /// Server chỉ chấp nhận access-2; access-1 đã hết hạn.
    void acceptOnly(String token, List<String> paths) {
      for (final path in paths) {
        server.replyWith(
          path,
          (o) => o.headers['Authorization'] == 'Bearer $token'
              ? (200, {'path': path})
              : (401, {'message': 'Token Expired!'}),
        );
      }
    }

    test('concurrent 401s refresh only once and both requests succeed', () async {
      acceptOnly('access-2', ['/auth/me', '/quotes/random']);
      refresher.answer = () async {
        // Refresh mất chút thời gian: request thứ hai kịp nhận 401 và xếp hàng.
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return const RefreshSucceeded(accessToken: 'access-2');
      };
      final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
        ..httpClientAdapter = server
        ..interceptors.add(interceptor);
      final oldToken = Options(headers: {'Authorization': 'Bearer access-1'});

      final responses = await Future.wait([
        dio.get<dynamic>('/auth/me', options: oldToken),
        dio.get<dynamic>('/quotes/random', options: oldToken),
      ]);

      expect(responses.map((r) => r.statusCode), [200, 200]);
      expect(refresher.calls, 1);
    });

    test(
      'queued 401 sent with an outdated token retries without refreshing',
      () async {
        storedAccessToken = 'access-2'; // request khác vừa refresh xong
        acceptOnly('access-2', ['/auth/me']);

        final handler = await handle401(sentToken: 'access-1');

        expect(refresher.calls, 0);
        expect(handler.resolved?.statusCode, 200);
        expect(
          server.requests.last.headers['Authorization'],
          'Bearer access-2',
        );
      },
    );

    test(
      'after a rejected refresh, queued 401s do not refresh again',
      () async {
        refresher.answer = () async => const RefreshRejected();

        await handle401();
        final second = await handle401();

        expect(refresher.calls, 1, reason: 'refresh token đó đã bị từ chối');
        expect(second.passedOn?.response?.statusCode, 401);
      },
    );
  });
}
