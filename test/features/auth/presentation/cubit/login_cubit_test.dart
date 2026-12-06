import 'package:bloc_test/bloc_test.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:reqres_in/src/core/error/error_event.dart';
import 'package:reqres_in/src/core/error/error_event_service.dart';
import 'package:reqres_in/src/core/error/error_severity.dart';
import 'package:reqres_in/src/core/network/failures.dart' as network;
import 'package:reqres_in/src/features/auth/data/models/auth_models.dart';
import 'package:reqres_in/src/features/auth/presentation/cubit/auth_state.dart';
import 'package:reqres_in/src/features/auth/presentation/cubit/login_cubit.dart';
import 'package:reqres_in/src/features/auth/repository/auth_repository.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  late MockAuthRepository repository;
  late ErrorEventService errorEventService;

  const user = AuthUser(
    id: 1,
    username: 'emilys',
    email: 'emily@x.com',
    firstName: 'Emily',
    lastName: 'Johnson',
    gender: 'female',
    image: 'https://x/img.png',
  );

  setUp(() {
    repository = MockAuthRepository();
    errorEventService = ErrorEventService();
  });

  tearDown(() {
    errorEventService.dispose();
  });

  group('LoginCubit', () {
    blocTest<LoginCubit, AuthState>(
      'login thành công → AuthLoading rồi AuthSuccess',
      build: () {
        when(
          () => repository.login('emilys', 'emilyspass', false),
        ).thenAnswer((_) async => const Right(user));
        return LoginCubit(repository, errorEventService);
      },
      act: (cubit) => cubit.login('emilys', 'emilyspass', false),
      expect: () => [isA<AuthLoading>(), const AuthSuccess(user)],
    );

    blocTest<LoginCubit, AuthState>(
      'login thất bại → AuthLoading rồi AuthFailure chứa đúng Failure gốc',
      build: () {
        when(() => repository.login('emilys', 'wrong', false)).thenAnswer(
          (_) async => const Left(network.AuthFailure.invalidCredentials),
        );
        return LoginCubit(repository, errorEventService);
      },
      act: (cubit) => cubit.login('emilys', 'wrong', false),
      expect: () => [
        isA<AuthLoading>(),
        isA<AuthFailure>().having(
          (s) => s.failure,
          'failure',
          isA<network.AuthFailure>(),
        ),
      ],
    );

    blocTest<LoginCubit, AuthState>(
      'nhận fatal AuthFailure từ Error Bus → AuthSessionExpired',
      build: () => LoginCubit(repository, errorEventService),
      act: (cubit) {
        errorEventService.emit(
          ErrorEvent(
            failure: network.AuthFailure.tokenExpired,
            severity: ErrorSeverity.fatal,
            source: 'TokenInterceptor',
          ),
        );
      },
      expect: () => [const AuthSessionExpired()],
    );
  });

  // Cold start: chỉ về Login khi phiên thật sự không dùng được;
  // lỗi tạm thời (server, mạng) thì ở lại splash để thử lại, token vẫn còn.
  group('checkAuthStatus', () {
    LoginCubit buildWith(Either<network.Failure, AuthUser> result) {
      when(() => repository.checkAuthStatus()).thenAnswer((_) async => result);
      return LoginCubit(repository, errorEventService);
    }

    blocTest<LoginCubit, AuthState>(
      'phiên hợp lệ → AuthSuccess',
      build: () => buildWith(const Right(user)),
      act: (cubit) => cubit.checkAuthStatus(),
      expect: () => [isA<AuthLoading>(), const AuthSuccess(user)],
    );

    blocTest<LoginCubit, AuthState>(
      'refresh trả 500 → AuthCheckFailed, không về Login',
      build: () => buildWith(
        const Left(network.ServerFailure('Server Error', statusCode: 500)),
      ),
      act: (cubit) => cubit.checkAuthStatus(),
      expect: () => [
        isA<AuthLoading>(),
        const AuthCheckFailed(
          network.ServerFailure('Server Error', statusCode: 500),
        ),
      ],
    );

    blocTest<LoginCubit, AuthState>(
      'mất mạng → AuthCheckFailed, không về Login',
      build: () => buildWith(const Left(network.ConnectionFailure.noInternet)),
      act: (cubit) => cubit.checkAuthStatus(),
      expect: () => [
        isA<AuthLoading>(),
        const AuthCheckFailed(network.ConnectionFailure.noInternet),
      ],
    );

    // Chỉ 5xx là tạm thời: 4xx thử lại cũng vậy, ở lại splash là kẹt.
    blocTest<LoginCubit, AuthState>(
      'server trả 404 → AuthInitial (về Login)',
      build: () => buildWith(
        const Left(network.ServerFailure('Not Found', statusCode: 404)),
      ),
      act: (cubit) => cubit.checkAuthStatus(),
      expect: () => [isA<AuthLoading>(), isA<AuthInitial>()],
    );

    blocTest<LoginCubit, AuthState>(
      'token hỏng (AuthFailure) → AuthInitial (về Login)',
      build: () => buildWith(const Left(network.AuthFailure.tokenExpired)),
      act: (cubit) => cubit.checkAuthStatus(),
      expect: () => [isA<AuthLoading>(), isA<AuthInitial>()],
    );

    // Refresh lỗi lần 3 lúc cold start: TokenInterceptor báo hết phiên lên
    // Error Bus, rồi 401 gốc mới về repository. Kết quả đến sau không được
    // ghi đè AuthSessionExpired (nếu không, router về /login thay vì
    // /session-expired).
    blocTest<LoginCubit, AuthState>(
      'hết phiên trong lúc kiểm tra → giữ AuthSessionExpired, không về Login',
      build: () {
        when(() => repository.checkAuthStatus()).thenAnswer((_) async {
          errorEventService.emit(
            ErrorEvent(
              failure: network.AuthFailure.tokenExpired,
              severity: ErrorSeverity.fatal,
              source: 'TokenInterceptor',
            ),
          );
          // Bus là broadcast stream: listener nhận event ở microtask sau.
          await Future<void>.delayed(Duration.zero);
          return const Left(network.AuthFailure.tokenExpired);
        });
        return LoginCubit(repository, errorEventService);
      },
      act: (cubit) => cubit.checkAuthStatus(),
      expect: () => [isA<AuthLoading>(), const AuthSessionExpired()],
    );

    blocTest<LoginCubit, AuthState>(
      'lỗi lạ (repository đã xoá token) → AuthInitial (về Login)',
      build: () => buildWith(const Left(network.UnknownFailure('boom'))),
      act: (cubit) => cubit.checkAuthStatus(),
      expect: () => [isA<AuthLoading>(), isA<AuthInitial>()],
    );
  });
}
