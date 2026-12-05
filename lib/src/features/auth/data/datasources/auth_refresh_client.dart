import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';
import 'package:reqres_in/src/features/auth/data/models/auth_models.dart';
import 'package:retrofit/retrofit.dart';

part 'auth_refresh_client.g.dart';

/// Client riêng cho refresh token, chạy trên Dio "bare" (không interceptor).
///
/// Không gộp vào [AuthClient]: Dio chính có TokenInterceptor (QueuedInterceptor),
/// nếu chính lời gọi refresh bị 401 thì lỗi đó phải xếp hàng chờ lỗi đang được
/// xử lý — mà lỗi đó lại đang chờ refresh → deadlock.
@lazySingleton
@RestApi()
abstract class AuthRefreshClient {
  @factoryMethod
  factory AuthRefreshClient(@Named('bare') Dio dio) = _AuthRefreshClient;

  @POST('/auth/refresh')
  Future<RefreshResponse> refresh(@Body() RefreshRequest body);
}
