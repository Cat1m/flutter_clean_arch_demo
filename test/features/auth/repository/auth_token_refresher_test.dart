import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reqres_in/src/core/auth/token_refresher.dart';
import 'package:reqres_in/src/features/auth/data/datasources/auth_refresh_client.dart';
import 'package:reqres_in/src/features/auth/data/models/auth_models.dart';
import 'package:reqres_in/src/features/auth/repository/auth_token_refresher.dart';

import '../../../helpers/fake_server.dart';

/// Phân loại kết quả của endpoint refresh DummyJSON thành [RefreshResult]:
/// chỉ khi server từ chối thì mới là hết phiên.
void main() {
  late FakeServer server;
  late AuthTokenRefresher refresher;

  setUp(() {
    server = FakeServer();
    final bareDio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = server;
    refresher = AuthTokenRefresher(AuthRefreshClient(bareDio));
  });

  test('200 with both tokens → RefreshSucceeded', () async {
    server.reply('/auth/refresh', 200, {
      'accessToken': 'access-2',
      'refreshToken': 'refresh-2',
    });

    final result = await refresher.refresh('refresh-1');

    expect(
      result,
      isA<RefreshSucceeded>()
          .having((r) => r.accessToken, 'accessToken', 'access-2')
          .having((r) => r.refreshToken, 'refreshToken', 'refresh-2'),
    );
    expect(
      server.requests.single.data,
      isA<RefreshRequest>().having(
        (r) => r.refreshToken,
        'refreshToken',
        'refresh-1',
      ),
    );
  });

  test('response without refreshToken still succeeds', () async {
    server.reply('/auth/refresh', 200, {'accessToken': 'access-2'});

    final result = await refresher.refresh('refresh-1');

    expect(
      result,
      isA<RefreshSucceeded>().having(
        (r) => r.refreshToken,
        'refreshToken',
        isNull,
      ),
    );
  });

  test('response without accessToken → RefreshRejected', () async {
    server.reply('/auth/refresh', 200, {'unexpected': true});

    expect(await refresher.refresh('refresh-1'), isA<RefreshRejected>());
  });

  for (final status in [400, 401, 403]) {
    test('$status from refresh endpoint → RefreshRejected', () async {
      server.reply('/auth/refresh', status, {'message': 'Invalid token'});

      expect(await refresher.refresh('refresh-1'), isA<RefreshRejected>());
    });
  }

  test('500 → RefreshUnavailable', () async {
    server.reply('/auth/refresh', 500);

    expect(await refresher.refresh('refresh-1'), isA<RefreshUnavailable>());
  });

  test('connection error → RefreshUnavailable', () async {
    server.unreachable('/auth/refresh');

    final result = await refresher.refresh('refresh-1');

    expect(
      result,
      isA<RefreshUnavailable>().having(
        (r) => r.error.type,
        'error.type',
        DioExceptionType.connectionError,
      ),
    );
  });
}
