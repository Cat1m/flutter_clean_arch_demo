import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';
import 'package:reqres_in/src/core/auth/auth_type.dart';
// Import Model nội bộ của Feature Auth (Đúng nguyên tắc)
import 'package:reqres_in/src/features/auth/data/models/auth_models.dart';
import 'package:retrofit/retrofit.dart';

part 'auth_client.g.dart';

/// Tự đăng ký DI ngay trong feature (không khai báo ở core/di).
@lazySingleton
@RestApi()
abstract class AuthClient {
  @factoryMethod
  factory AuthClient(Dio dio) = _AuthClient;

  // Chỉ chứa API liên quan đến Auth
  @POST('/auth/login')
  @noAuth
  Future<LoginResponse> login(@Body() LoginRequest body);

  @POST('/auth/refresh')
  @noAuth
  Future<RefreshResponse> refresh(@Body() RefreshRequest body);

  /// Gọi /auth/me chỉ để xác thực token còn hợp lệ, bỏ qua body.
  /// Không trả `User` để feature auth không phụ thuộc model của feature user.
  @GET('/auth/me')
  @userToken
  Future<void> verifyToken();
}
