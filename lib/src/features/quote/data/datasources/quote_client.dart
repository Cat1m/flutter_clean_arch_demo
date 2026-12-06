import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';
import 'package:reqres_in/src/core/auth/auth_type.dart';
import 'package:reqres_in/src/core/network/error_interceptor.dart';
import 'package:reqres_in/src/features/quote/data/models/quote_model.dart';
import 'package:retrofit/retrofit.dart';

part 'quote_client.g.dart';

/// Tự đăng ký DI ngay trong feature (không khai báo ở core/di).
@lazySingleton
@RestApi()
abstract class QuoteClient {
  @factoryMethod
  factory QuoteClient(Dio dio) = _QuoteClient;

  // Chỉ chứa API liên quan đến Quote
  @GET('/quotes/random')
  @noAuth
  // Thẻ quote có UI lỗi riêng → không báo thêm qua Error Bus
  @localErrors
  // Không gắn tag Log -> Mặc định là Basic (do LoggerInterceptor config)
  Future<QuoteModel> getRandomQuote();
}
