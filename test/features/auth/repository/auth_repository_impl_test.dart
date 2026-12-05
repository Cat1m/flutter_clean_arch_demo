import 'dart:convert';

import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:reqres_in/src/core/network/cache_store.dart';
import 'package:reqres_in/src/core/network/failures.dart';
import 'package:reqres_in/src/core/storage/secure_storage_service.dart';
import 'package:reqres_in/src/core/storage/settings_service.dart';
import 'package:reqres_in/src/features/auth/data/datasources/auth_client.dart';
import 'package:reqres_in/src/features/auth/data/models/auth_models.dart';
import 'package:reqres_in/src/features/auth/repository/auth_repository_impl.dart';

class MockAuthClient extends Mock implements AuthClient {}

class MockSecureStorageService extends Mock implements SecureStorageService {}

class MockSettingsService extends Mock implements SettingsService {}

void main() {
  late MockAuthClient api;
  late MockSecureStorageService storage;
  late MockSettingsService settings;
  late InMemoryCacheStore cache;
  late InMemoryCacheStore persistentCache;
  late AuthRepositoryImpl repository;

  const response = LoginResponse(
    id: 1,
    username: 'emilys',
    email: 'emily@example.com',
    firstName: 'Emily',
    lastName: 'Johnson',
    gender: 'female',
    image: 'https://example.com/a.png',
    accessToken: 'access',
    refreshToken: 'refresh',
  );

  DioException dioError(Object error) => DioException(
    requestOptions: RequestOptions(path: '/test'),
    error: error,
  );

  setUpAll(() {
    registerFallbackValue(const LoginRequest(username: '', password: ''));
  });

  setUp(() {
    api = MockAuthClient();
    storage = MockSecureStorageService();
    settings = MockSettingsService();
    cache = InMemoryCacheStore();
    persistentCache = InMemoryCacheStore();
    repository = AuthRepositoryImpl(
      api,
      storage,
      settings,
      cache,
      persistentCache,
    );

    when(() => storage.saveUserToken(any())).thenAnswer((_) async {});
    when(() => storage.saveRefreshToken(any())).thenAnswer((_) async {});
    when(() => storage.saveUserJson(any())).thenAnswer((_) async {});
    when(() => storage.clearAllTokens()).thenAnswer((_) async {});
    when(() => settings.saveRememberMe(any())).thenAnswer((_) async {});
  });

  group('login', () {
    test(
      'rememberMe = true → lưu cả 2 token, user data và cờ remember',
      () async {
        when(() => api.login(any())).thenAnswer((_) async => response);

        final result = await repository.login('emilys', 'pw', true);

        expect(result, Right<Failure, AuthUser>(response.user));
        verify(() => storage.saveUserToken('access')).called(1);
        verify(() => storage.saveRefreshToken('refresh')).called(1);
        verify(
          () => storage.saveUserJson(jsonEncode(response.user.toJson())),
        ).called(1);
        verify(() => settings.saveRememberMe(true)).called(1);
      },
    );

    test('stored user data does not contain tokens', () async {
      when(() => api.login(any())).thenAnswer((_) async => response);

      await repository.login('emilys', 'pw', true);

      final saved =
          verify(() => storage.saveUserJson(captureAny())).captured.single
              as String;
      // Token đã có key riêng; blob user giữ thêm bản sao sẽ cũ đi sau refresh.
      expect(saved, isNot(contains('access')));
      expect(saved, isNot(contains('refresh')));
      expect(saved, contains('emilys'));
    });

    test('rememberMe = false → xoá token cũ, chỉ lưu access token', () async {
      when(() => api.login(any())).thenAnswer((_) async => response);

      await repository.login('emilys', 'pw', false);

      verify(() => storage.clearAllTokens()).called(1);
      verify(() => storage.saveUserToken('access')).called(1);
      verifyNever(() => storage.saveRefreshToken(any()));
      verify(() => settings.saveRememberMe(false)).called(1);
    });

    test(
      'DioException mang Failure từ interceptor → trả đúng Failure đó',
      () async {
        when(
          () => api.login(any()),
        ).thenThrow(dioError(AuthFailure.invalidCredentials));

        final result = await repository.login('emilys', 'bad', true);

        expect(
          result,
          const Left<Failure, AuthUser>(AuthFailure.invalidCredentials),
        );
      },
    );
  });

  group('checkAuthStatus', () {
    test('remember me tắt → AuthFailure, không gọi API', () async {
      when(() => settings.getRememberMe()).thenReturn(false);

      final result = await repository.checkAuthStatus();

      expect(result.isLeft(), isTrue);
      verifyNever(() => api.verifyToken());
    });

    test('token hợp lệ + có user data → trả user data', () async {
      when(() => settings.getRememberMe()).thenReturn(true);
      when(() => api.verifyToken()).thenAnswer((_) async {});
      when(
        () => storage.getUserJson(),
      ).thenAnswer((_) async => jsonEncode(response.user.toJson()));

      final result = await repository.checkAuthStatus();

      expect(result, Right<Failure, AuthUser>(response.user));
      verifyNever(() => storage.saveUserJson(any()));
    });

    test('legacy user data with tokens is rewritten without tokens', () async {
      when(() => settings.getRememberMe()).thenReturn(true);
      when(() => api.verifyToken()).thenAnswer((_) async {});
      // Blob do bản cũ lưu: JSON của LoginResponse, có cả 2 token.
      when(
        () => storage.getUserJson(),
      ).thenAnswer((_) async => jsonEncode(response.toJson()));

      final result = await repository.checkAuthStatus();

      expect(result.isRight(), isTrue, reason: 'blob cũ vẫn đọc được');
      final rewritten =
          verify(() => storage.saveUserJson(captureAny())).captured.single
              as String;
      expect(rewritten, isNot(contains('access')));
      expect(rewritten, contains('emilys'));
    });

    test('invalid stored user JSON logs out as invalid user data', () async {
      when(() => settings.getRememberMe()).thenReturn(true);
      when(() => api.verifyToken()).thenAnswer((_) async {});
      // Dữ liệu user thiếu field: LoginResponse.fromJson ném TypeError.
      when(() => storage.getUserJson()).thenAnswer((_) async => '{"id": 1}');

      final result = await repository.checkAuthStatus();

      expect(
        result,
        const Left<Failure, AuthUser>(
          AuthFailure('Dữ liệu người dùng không hợp lệ'),
        ),
      );
      verify(() => storage.clearAllTokens()).called(1);
    });

    test('AuthFailure (401) → xoá token', () async {
      when(() => settings.getRememberMe()).thenReturn(true);
      when(
        () => api.verifyToken(),
      ).thenThrow(dioError(AuthFailure.unauthorized));

      final result = await repository.checkAuthStatus();

      expect(result, const Left<Failure, AuthUser>(AuthFailure.unauthorized));
      verify(() => storage.clearAllTokens()).called(1);
    });

    test('mất mạng (ConnectionFailure) → KHÔNG xoá token', () async {
      when(() => settings.getRememberMe()).thenReturn(true);
      when(
        () => api.verifyToken(),
      ).thenThrow(dioError(ConnectionFailure.noInternet));

      final result = await repository.checkAuthStatus();

      expect(
        result,
        const Left<Failure, AuthUser>(ConnectionFailure.noInternet),
      );
      verifyNever(() => storage.clearAllTokens());
    });
  });

  group('cache theo phiên', () {
    final entry = CacheEntry(
      data: '{"id":1}',
      cachedAt: DateTime(2026, 12, 5),
      ttl: const Duration(days: 1),
    );

    Future<void> fillCaches() async {
      await cache.put('user_me', entry);
      await persistentCache.put('user_me', entry);
    }

    Future<bool> cachesEmpty() async =>
        await cache.get('user_me') == null &&
        await persistentCache.get('user_me') == null;

    test('logout clears both cache stores', () async {
      await fillCaches();

      await repository.logout();

      expect(await cachesEmpty(), isTrue);
    });

    test('successful login clears both cache stores', () async {
      // Phiên trước hết hạn mà không logout, rồi người khác đăng nhập.
      await fillCaches();
      when(() => api.login(any())).thenAnswer((_) async => response);

      await repository.login('emilys', 'pw', true);

      expect(await cachesEmpty(), isTrue);
    });

    test('failed login keeps the cache', () async {
      await fillCaches();
      when(
        () => api.login(any()),
      ).thenThrow(dioError(ConnectionFailure.noInternet));

      await repository.login('emilys', 'pw', true);

      expect(await cachesEmpty(), isFalse);
    });
  });
}
