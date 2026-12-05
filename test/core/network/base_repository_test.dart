import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reqres_in/src/core/network/base_repository.dart';
import 'package:reqres_in/src/core/network/failures.dart';

class _Repo with BaseRepository {}

/// Lỗi parse (server đổi schema) phải giữ lại lỗi gốc để debug được,
/// không biến thành một câu "lỗi không xác định" trống trơn.
void main() {
  final repo = _Repo();

  Failure leftOf<T>(Either<Failure, T> result) =>
      result.fold((f) => f, (_) => fail('expected Left'));

  test(
    'TypeError from parsing becomes UnknownFailure carrying the original error',
    () async {
      // Giống code Retrofit sinh ra khi server trả id dạng String.
      final result = await repo.safeApiCall<int>(
        () async => ('42' as dynamic) as int,
      );

      expect(
        leftOf(result),
        isA<UnknownFailure>().having(
          (f) => f.errorObject,
          'errorObject',
          isA<TypeError>(),
        ),
      );
    },
  );

  test(
    'mapper error becomes UnknownFailure carrying the original error',
    () async {
      final result = await repo.safeApiCallWithMapping<String, int>(
        () async => 'not a number',
        int.parse,
      );

      expect(
        leftOf(result),
        isA<UnknownFailure>().having(
          (f) => f.errorObject,
          'errorObject',
          isA<FormatException>(),
        ),
      );
    },
  );
}
