import 'package:dio/dio.dart';
import 'package:reqres_in/src/core/auth/auth_type.dart';
import 'package:reqres_in/src/features/quote/data/models/quote_model.dart';
import 'package:retrofit/retrofit.dart';

part 'quote_client.g.dart';

@RestApi()
abstract class QuoteClient {
  factory QuoteClient(Dio dio, {String baseUrl}) = _QuoteClient;

  // Chỉ chứa API liên quan đến Quote
  @GET('/quotes/random')
  @noAuth
  // Không gắn tag Log -> Mặc định là Basic (do LoggerInterceptor config)
  Future<QuoteModel> getRandomQuote();
}
