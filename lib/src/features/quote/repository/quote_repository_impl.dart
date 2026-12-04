import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:reqres_in/src/core/network/network.dart';
import 'package:reqres_in/src/features/quote/data/datasources/quote_client.dart';
import 'package:reqres_in/src/features/quote/data/models/quote_model.dart';
import 'package:reqres_in/src/features/quote/repository/quote_repository.dart';

@LazySingleton(as: QuoteRepository)
class QuoteRepositoryImpl with BaseRepository implements QuoteRepository {
  final QuoteClient _apiService;

  QuoteRepositoryImpl(this._apiService);

  @override
  Future<Either<Failure, QuoteModel>> getRandomQuote() =>
      safeApiCall(() => _apiService.getRandomQuote());
}
