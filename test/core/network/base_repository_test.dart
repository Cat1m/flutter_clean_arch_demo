import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reqres_in/src/core/network/base_repository.dart';
import 'package:reqres_in/src/core/network/cache_store.dart';
import 'package:reqres_in/src/core/network/failures.dart';

class _Repo with BaseRepository {}

/// Cache store hỏng: ghi luôn lỗi (vd SharedPreferences đầy, plugin lỗi).
class _BrokenWriteStore extends InMemoryCacheStore {
  @override
  Future<void> put(String key, CacheEntry entry) async =>
      throw StateError('disk full');
}

/// Lời gọi API thất bại với [failure], như sau khi qua ErrorInterceptor.
Future<String> Function() failingWith(Failure failure) =>
    () async => throw DioException(
      requestOptions: RequestOptions(path: '/x'),
      error: failure,
    );

/// Entry đã lưu từ [age] trước, sống [ttl].
CacheEntry entry(String data, {required Duration age, required Duration ttl}) =>
    CacheEntry(data: data, cachedAt: DateTime.now().subtract(age), ttl: ttl);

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

  group('cache', () {
    String toJson(String data) => data;
    String fromJson(String json) => json;

    test('cache write failure still returns the API data', () async {
      final result = await repo.apiFirstWithCacheFallback<String>(
        apiCall: () async => 'fresh',
        cacheStore: _BrokenWriteStore(),
        cacheKey: 'k',
        toJson: toJson,
        fromJson: fromJson,
      );

      expect(result, const Right<Failure, String>('fresh'));
    });

    test(
      'cacheFirst: cache write failure still returns the API data',
      () async {
        final result = await repo.cacheFirstWithTtl<String>(
          apiCall: () async => 'fresh',
          cacheStore: _BrokenWriteStore(),
          cacheKey: 'k',
          toJson: toJson,
          fromJson: fromJson,
        );

        expect(result, const Right<Failure, String>('fresh'));
      },
    );

    test('cacheFirst does not serve stale data on AuthFailure', () async {
      final store = InMemoryCacheStore();
      await store.put(
        'k',
        entry(
          'old',
          age: const Duration(hours: 1),
          ttl: const Duration(minutes: 10),
        ),
      );

      final result = await repo.cacheFirstWithTtl<String>(
        apiCall: failingWith(AuthFailure.unauthorized),
        cacheStore: store,
        cacheKey: 'k',
        toJson: toJson,
        fromJson: fromJson,
      );

      expect(leftOf(result), isA<AuthFailure>());
    });

    test('cacheFirst serves stale data when offline', () async {
      final store = InMemoryCacheStore();
      await store.put(
        'k',
        entry(
          'old',
          age: const Duration(hours: 1),
          ttl: const Duration(minutes: 10),
        ),
      );

      final result = await repo.cacheFirstWithTtl<String>(
        apiCall: failingWith(ConnectionFailure.noInternet),
        cacheStore: store,
        cacheKey: 'k',
        toJson: toJson,
        fromJson: fromJson,
      );

      expect(result, const Right<Failure, String>('old'));
    });

    group('stale-while-revalidate', () {
      late InMemoryCacheStore store;
      late int apiCalls;
      String? revalidated;

      setUp(() {
        store = InMemoryCacheStore();
        apiCalls = 0;
        revalidated = null;
      });

      Future<Either<Failure, String>> swr() =>
          repo.staleWhileRevalidate<String>(
            apiCall: () async {
              apiCalls++;
              return 'fresh';
            },
            cacheStore: store,
            cacheKey: 'k',
            toJson: toJson,
            fromJson: fromJson,
            ttl: const Duration(minutes: 30),
            onRevalidated: (data) => revalidated = data,
          );

      test('fresh cache is returned without calling the API', () async {
        await store.put(
          'k',
          entry(
            'old',
            age: const Duration(minutes: 1),
            ttl: const Duration(minutes: 30),
          ),
        );

        final result = await swr();
        await Future<void>.delayed(Duration.zero);

        expect(result, const Right<Failure, String>('old'));
        expect(apiCalls, 0, reason: 'cache còn hạn thì không cần gọi API');
      });

      test(
        'stale cache is returned and revalidated in the background',
        () async {
          await store.put(
            'k',
            entry(
              'old',
              age: const Duration(hours: 1),
              ttl: const Duration(minutes: 30),
            ),
          );

          final result = await swr();
          await Future<void>.delayed(Duration.zero);

          expect(result, const Right<Failure, String>('old'));
          expect(apiCalls, 1);
          expect(revalidated, 'fresh');
          expect((await store.get('k'))?.data, 'fresh');
        },
      );
    });
  });
}
