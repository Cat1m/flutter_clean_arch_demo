import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:reqres_in/src/core/network/failures.dart';
import 'package:reqres_in/src/features/user/models/user_model.dart';
import 'package:reqres_in/src/features/user/repository/user_repository_impl.dart';
import 'package:reqres_in/src/shared/data/remote/api_service.dart';

class MockApiService extends Mock implements ApiService {}

class FakeUser extends Fake implements User {}

void main() {
  late MockApiService api;
  late UserRepositoryImpl repository;

  setUp(() {
    api = MockApiService();
    repository = UserRepositoryImpl(api);
  });

  test('getMe thành công → Right(user)', () async {
    final user = FakeUser();
    when(() => api.getMe()).thenAnswer((_) async => user);

    final result = await repository.getMe();

    expect(result, Right<Failure, User>(user));
  });

  test('DioException mang Failure → Left(failure)', () async {
    when(() => api.getMe()).thenThrow(
      DioException(
        requestOptions: RequestOptions(path: '/auth/me'),
        error: AuthFailure.unauthorized,
      ),
    );

    final result = await repository.getMe();

    expect(result, const Left<Failure, User>(AuthFailure.unauthorized));
  });
}
