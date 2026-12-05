import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:reqres_in/src/core/auth/interceptors/token_interceptor.dart';
import 'package:reqres_in/src/core/error/error_event.dart';
import 'package:reqres_in/src/core/error/error_event_service.dart';
import 'package:reqres_in/src/core/storage/secure_storage_service.dart';

class _MockStorage extends Mock implements SecureStorageService {}

/// Server giả: mỗi path trả về một kết quả soạn sẵn, không cần mạng thật.
class _FakeServer implements HttpClientAdapter {
  final Map<String, Object Function()> routes = {};
  final List<RequestOptions> requests = [];

  /// Trả response JSON với [status] cho [path].
  void reply(String path, int status, [Object body = const {}]) =>
      routes[path] = () => (status, body);

  /// Làm [path] lỗi kết nối (không tới được server).
  void unreachable(String path) =>
      routes[path] = () => throw DioException.connectionError(
        requestOptions: RequestOptions(path: path),
        reason: 'network unreachable',
      );

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final (status, body) = routes[options.path]!() as (int, Object);
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _Handler extends ErrorInterceptorHandler {
  Response<dynamic>? resolved;
  DioException? passedOn;

  @override
  void resolve(Response<dynamic> response) => resolved = response;

  @override
  void next(DioException err) => passedOn = err;
}

/// Luồng 401 → refresh → retry: chỉ logout khi chính lời gọi refresh bị
/// server từ chối; các lỗi khác giữ phiên và chuyển lỗi thật đi tiếp.
void main() {
  late _MockStorage storage;
  late ErrorEventService errorBus;
  late List<ErrorEvent> events;
  late _FakeServer server;
  late TokenInterceptor interceptor;

  setUp(() {
    storage = _MockStorage();
    when(() => storage.getRefreshToken()).thenAnswer((_) async => 'refresh-1');
    when(() => storage.saveUserToken(any())).thenAnswer((_) async {});
    when(() => storage.saveRefreshToken(any())).thenAnswer((_) async {});

    errorBus = ErrorEventService();
    events = [];
    errorBus.errorStream.listen(events.add);

    server = _FakeServer();
    final bareDio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = server;
    interceptor = TokenInterceptor(storage, errorBus, bareDio);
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
      server
        ..reply('/auth/refresh', 200, {
          'accessToken': 'access-2',
          'refreshToken': 'refresh-2',
        })
        ..reply('/auth/me', 200, {'id': 1});

      final handler = await handle401();

      expect(handler.resolved?.statusCode, 200);
      expect(server.requests.last.headers['Authorization'], 'Bearer access-2');
      verify(() => storage.saveUserToken('access-2')).called(1);
      verify(() => storage.saveRefreshToken('refresh-2')).called(1);
      expect(events, isEmpty);
    },
  );

  test(
    'retried request failing with 500 passes the 500 on and keeps the session',
    () async {
      server
        ..reply('/auth/refresh', 200, {'accessToken': 'access-2'})
        ..reply('/auth/me', 500, {'message': 'boom'});

      final handler = await handle401();

      expect(handler.passedOn?.response?.statusCode, 500);
      expect(events, isEmpty, reason: 'lỗi server không phải hết phiên');
    },
  );

  test('refresh rejected with 401 expires the session', () async {
    server.reply('/auth/refresh', 401);

    final handler = await handle401();

    expect(handler.passedOn?.response?.statusCode, 401);
    expect(events, hasLength(1));
  });

  test('refresh response without accessToken expires the session', () async {
    server
      ..reply('/auth/refresh', 200, {'unexpected': true})
      ..reply('/auth/me', 200, {'id': 1});

    final handler = await handle401();

    expect(
      server.requests.map((r) => r.path),
      isNot(contains('/auth/me')),
      reason: 'không retry với "Bearer null"',
    );
    expect(handler.resolved, isNull);
    expect(events, hasLength(1));
  });

  test('refresh failing with a connection error keeps the session', () async {
    server.unreachable('/auth/refresh');

    final handler = await handle401();

    expect(handler.passedOn?.type, DioExceptionType.connectionError);
    expect(events, isEmpty, reason: 'mất mạng không phải hết phiên');
  });
}
