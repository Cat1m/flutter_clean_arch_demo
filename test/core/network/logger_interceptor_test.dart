import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reqres_in/src/core/network/logger_interceptor.dart';
import 'package:reqres_in/src/core/network/models/log_mode.dart';

import '../../helpers/fake_server.dart';

/// Body dạng object có `toJson`, giống DTO freezed (vd `LoginRequest`).
class _Credentials {
  const _Credentials(this.username, this.password);

  final String username;
  final String password;

  Map<String, dynamic> toJson() => {'username': username, 'password': password};
}

void main() {
  late FakeServer server;
  late Dio dio;
  late List<String> lines;

  setUp(() {
    server = FakeServer();
    lines = [];
    dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = server
      ..interceptors.add(
        LoggerInterceptor(
          requestMode: LogMode.full,
          responseMode: LogMode.full,
          log: lines.add,
        ),
      );
  });

  String output() => lines.join('\n');

  test('password in request body is masked', () async {
    server.reply('/auth/login', 200);

    await dio.post<void>(
      '/auth/login',
      data: const _Credentials('emilys', 'emilyspass'),
    );

    expect(output(), isNot(contains('emilyspass')));
    expect(output(), contains('"password": "***"'));
    expect(output(), contains('emilys'), reason: 'username không nhạy cảm');
  });

  test('nested refreshToken in response is masked', () async {
    server.reply('/auth/login', 200, {
      'accessToken': 'access-abc',
      'session': {'refresh_token': 'refresh-xyz', 'expiresIn': 60},
    });

    await dio.post<void>('/auth/login');

    expect(output(), isNot(contains('access-abc')));
    expect(output(), isNot(contains('refresh-xyz')));
    expect(output(), contains('"expiresIn": 60'));
  });

  test('token in query parameters is masked', () async {
    server.reply('/verify', 200);

    await dio.get<void>('/verify', queryParameters: {'token': 'q-secret'});

    // Token lộ được qua cả dòng URL lẫn dòng Query Parameters.
    expect(output(), isNot(contains('q-secret')));
    expect(output(), contains('/verify'));
  });

  test('redaction does not change the request sent', () async {
    server.reply('/auth/login', 200);

    await dio.post<void>(
      '/auth/login',
      data: {'username': 'emilys', 'password': 'emilyspass'},
    );

    expect(server.requests.single.data, {
      'username': 'emilys',
      'password': 'emilyspass',
    });
  });

  test(
    'keys that only contain a sensitive word are logged unchanged',
    () async {
      server.reply('/auth/login', 200, {'tokenType': 'Bearer'});

      await dio.post<void>('/auth/login');

      expect(output(), contains('"tokenType": "Bearer"'));
    },
  );
}
