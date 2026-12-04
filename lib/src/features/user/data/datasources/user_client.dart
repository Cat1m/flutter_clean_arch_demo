import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';
import 'package:reqres_in/src/core/auth/auth_type.dart';
import 'package:reqres_in/src/features/user/data/models/user_model.dart';
import 'package:retrofit/retrofit.dart';

part 'user_client.g.dart';

/// Tự đăng ký DI ngay trong feature (không khai báo ở core/di).
@lazySingleton
@RestApi()
abstract class UserClient {
  @factoryMethod
  factory UserClient(Dio dio) = _UserClient;

  // Chỉ chứa API liên quan đến User
  @GET('/auth/me')
  @userToken
  Future<User> getMe();
}
