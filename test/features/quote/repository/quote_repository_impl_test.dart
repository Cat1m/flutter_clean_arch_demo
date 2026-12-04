import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:reqres_in/src/core/network/failures.dart';
import 'package:reqres_in/src/features/quote/data/datasources/quote_client.dart';
import 'package:reqres_in/src/features/quote/data/models/quote_model.dart';
import 'package:reqres_in/src/features/quote/repository/quote_repository_impl.dart';

class MockQuoteClient extends Mock implements QuoteClient {}

void main() {
  late MockQuoteClient api;
  late QuoteRepositoryImpl repository;

  const quote = QuoteModel(
    id: 1,
    quote: 'Stay hungry, stay foolish.',
    author: 'Steve Jobs',
  );

  setUp(() {
    api = MockQuoteClient();
    repository = QuoteRepositoryImpl(api);
  });

  test('getRandomQuote thành công → Right(quote)', () async {
    when(() => api.getRandomQuote()).thenAnswer((_) async => quote);

    final result = await repository.getRandomQuote();

    expect(result, const Right<Failure, QuoteModel>(quote));
  });

  test('mất mạng → Left(ConnectionFailure)', () async {
    when(() => api.getRandomQuote()).thenThrow(
      DioException(
        requestOptions: RequestOptions(path: '/quotes/random'),
        error: ConnectionFailure.noInternet,
      ),
    );

    final result = await repository.getRandomQuote();

    expect(
      result,
      const Left<Failure, QuoteModel>(ConnectionFailure.noInternet),
    );
  });
}
