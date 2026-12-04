import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:reqres_in/src/core/network/failures.dart';
import 'package:reqres_in/src/core/storage/secure_storage_service.dart';
import 'package:reqres_in/src/core/storage/settings_service.dart';
import 'package:reqres_in/src/features/auth/models/auth_models.dart';
import 'package:reqres_in/src/features/auth/repository/auth_repository_impl.dart';
import 'package:reqres_in/src/features/user/models/user_model.dart';
import 'package:reqres_in/src/shared/data/remote/api_service.dart';

class MockApiService extends Mock implements ApiService {}

class MockSecureStorageService extends Mock implements SecureStorageService {}

class MockSettingsService extends Mock implements SettingsService {}

class FakeUser extends Fake implements User {}

void main() {
  late MockApiService api;
  late MockSecureStorageService storage;
  late MockSettingsService settings;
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
    registerFallbackValue(response);
  });

  setUp(() {
    api = MockApiService();
    storage = MockSecureStorageService();
    settings = MockSettingsService();
    repository = AuthRepositoryImpl(api, storage, settings);

    when(() => storage.saveUserToken(any())).thenAnswer((_) async {});
    when(() => storage.saveRefreshToken(any())).thenAnswer((_) async {});
    when(() => storage.saveUserData(any())).thenAnswer((_) async {});
    when(() => storage.clearAllTokens()).thenAnswer((_) async {});
    when(() => settings.saveRememberMe(any())).thenAnswer((_) async {});
  });

  group('login', () {
    test(
      'rememberMe = true → lưu cả 2 token, user data và cờ remember',
      () async {
        when(() => api.login(any())).thenAnswer((_) async => response);

        final result = await repository.login('emilys', 'pw', true);

        expect(result, const Right<Failure, LoginResponse>(response));
        verify(() => storage.saveUserToken('access')).called(1);
        verify(() => storage.saveRefreshToken('refresh')).called(1);
        verify(() => storage.saveUserData(response)).called(1);
        verify(() => settings.saveRememberMe(true)).called(1);
      },
    );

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
          const Left<Failure, LoginResponse>(AuthFailure.invalidCredentials),
        );
      },
    );
  });

  group('checkAuthStatus', () {
    test('remember me tắt → AuthFailure, không gọi API', () async {
      when(() => settings.getRememberMe()).thenReturn(false);

      final result = await repository.checkAuthStatus();

      expect(result.isLeft(), isTrue);
      verifyNever(() => api.getMe());
    });

    test('token hợp lệ + có user data → trả user data', () async {
      when(() => settings.getRememberMe()).thenReturn(true);
      when(() => api.getMe()).thenAnswer((_) async => FakeUser());
      when(() => storage.getUserData()).thenAnswer((_) async => response);

      final result = await repository.checkAuthStatus();

      expect(result, const Right<Failure, LoginResponse>(response));
    });

    test('AuthFailure (401) → xoá token', () async {
      when(() => settings.getRememberMe()).thenReturn(true);
      when(() => api.getMe()).thenThrow(dioError(AuthFailure.unauthorized));

      final result = await repository.checkAuthStatus();

      expect(
        result,
        const Left<Failure, LoginResponse>(AuthFailure.unauthorized),
      );
      verify(() => storage.clearAllTokens()).called(1);
    });

    test('mất mạng (ConnectionFailure) → KHÔNG xoá token', () async {
      when(() => settings.getRememberMe()).thenReturn(true);
      when(() => api.getMe()).thenThrow(dioError(ConnectionFailure.noInternet));

      final result = await repository.checkAuthStatus();

      expect(
        result,
        const Left<Failure, LoginResponse>(ConnectionFailure.noInternet),
      );
      verifyNever(() => storage.clearAllTokens());
    });
  });
}
