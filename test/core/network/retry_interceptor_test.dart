import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reqres_in/src/core/error/error_event.dart';
import 'package:reqres_in/src/core/error/error_event_service.dart';
import 'package:reqres_in/src/core/network/error_interceptor.dart';
import 'package:reqres_in/src/core/network/retry_interceptor.dart';

import '../../helpers/fake_server.dart';

/// Retry chỉ an toàn với request gửi lại nhiều lần vẫn cùng kết quả,
/// và phải nghe lời server khi nó bảo chờ (Retry-After).
void main() {
  late FakeServer server;
  late ErrorEventService errorBus;
  late List<ErrorEvent> events;
  late List<Duration> waits;
  late Dio dio;

  setUp(() {
    server = FakeServer();
    errorBus = ErrorEventService();
    events = [];
    errorBus.errorStream.listen(events.add);
    waits = [];

    // Cùng thứ tự với DioClient: Retry rồi mới tới Error.
    dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = server;
    dio.interceptors.addAll([
      RetryInterceptor(dio: dio, wait: (d) async => waits.add(d)),
      ErrorInterceptor(errorEventService: errorBus),
    ]);
  });

  tearDown(() => errorBus.dispose());

  /// Lần đầu trả [firstStatus], các lần sau trả 200.
  void failOnceWith(String path, int firstStatus) {
    var calls = 0;
    server.replyWith(
      path,
      (_) => ++calls == 1 ? (firstStatus, const {}) : (200, {'ok': true}),
    );
  }

  test('GET failing with 503 then 200 succeeds after one retry', () async {
    failOnceWith('/quotes/random', 503);

    final response = await dio.get<dynamic>('/quotes/random');

    expect(response.statusCode, 200);
    expect(server.count('/quotes/random'), 2);
  });

  test('POST failing with 502 is not retried', () async {
    failOnceWith('/orders', 502);

    await expectLater(
      dio.post<dynamic>('/orders', data: {'item': 1}),
      throwsA(isA<DioException>()),
    );
    expect(server.count('/orders'), 1, reason: 'gửi lại có thể tạo đơn trùng');
  });

  test('POST marked retryable is retried', () async {
    failOnceWith('/orders', 502);

    final response = await dio.post<dynamic>(
      '/orders',
      data: {'item': 1},
      options: Options(extra: retryable.data),
    );

    expect(response.statusCode, 200);
    expect(server.count('/orders'), 2);
  });

  test('Retry-After header extends the wait', () async {
    failOnceWith('/quotes/random', 429);
    server.responseHeaders['/quotes/random'] = {
      'retry-after': ['7'],
    };

    await dio.get<dynamic>('/quotes/random');

    expect(waits, [const Duration(seconds: 7)]);
  });

  test('Retry-After is capped at 30 seconds', () async {
    failOnceWith('/quotes/random', 503);
    server.responseHeaders['/quotes/random'] = {
      'retry-after': ['120'],
    };

    await dio.get<dynamic>('/quotes/random');

    expect(waits, [const Duration(seconds: 30)]);
  });

  test('exhausted retries emit to the error bus exactly once', () async {
    server.reply('/quotes/random', 503);

    await expectLater(
      dio.get<dynamic>('/quotes/random'),
      throwsA(isA<DioException>()),
    );
    await Future<void>.delayed(Duration.zero);

    expect(
      server.count('/quotes/random'),
      4,
      reason: '1 lần gốc + 3 lần retry',
    );
    expect(events, hasLength(1), reason: 'user chỉ cần thấy lỗi cuối cùng');
    expect(waits, [
      const Duration(seconds: 1),
      const Duration(seconds: 2),
      const Duration(seconds: 4),
    ]);
  });
}
