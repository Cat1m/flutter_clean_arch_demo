import 'dart:convert';

import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';
import 'package:reqres_in/src/core/logging/app_logger.dart';
import 'package:reqres_in/src/core/network/cache_store.dart';
import 'package:reqres_in/src/core/network/failures.dart';
import 'package:reqres_in/src/core/storage/secure_storage_service.dart';
import 'package:reqres_in/src/core/storage/settings_service.dart';
import 'package:reqres_in/src/features/auth/data/datasources/auth_client.dart';
import 'package:reqres_in/src/features/auth/data/models/auth_models.dart';
import 'package:reqres_in/src/features/auth/repository/auth_repository.dart';

@LazySingleton(as: AuthRepository)
class AuthRepositoryImpl implements AuthRepository {
  final AuthClient _apiService;
  final SecureStorageService _storageService;
  final SettingsService _settingsService;

  /// Cache API của user hiện tại (in-memory + persistent): phải xoá khi đổi
  /// phiên, nếu không user sau thấy dữ liệu của user trước.
  final CacheStore _cache;
  final CacheStore _persistentCache;

  AuthRepositoryImpl(
    this._apiService,
    this._storageService,
    this._settingsService,
    this._cache,
    @Named('persistent') this._persistentCache,
  );

  @override
  Future<Either<Failure, AuthUser>> login(
    String email,
    String password,
    bool rememberMe,
  ) async {
    try {
      final loginResponse = await _apiService.login(
        LoginRequest(
          username: email,
          password: password,
          //expiresInMins: 1 //! test thôi mặc định 60p rồi
        ),
      );

      // Phiên mới: bỏ cache của phiên trước (có thể là user khác, vd phiên
      // trước hết hạn mà không logout).
      await _clearCaches();

      if (rememberMe) {
        // --- PHIÊN ĐĂNG NHẬP "VĨNH VIỄN" ---
        await _storageService.saveUserToken(loginResponse.accessToken);
        await _storageService.saveRefreshToken(loginResponse.refreshToken);
        await _storageService.saveUserJson(
          jsonEncode(loginResponse.user.toJson()),
        );
        await _settingsService.saveRememberMe(true);
      } else {
        // --- PHIÊN ĐĂNG NHẬP "TẠM THỜI" ---
        // 1. Dọn dẹp mọi token cũ
        await _storageService.clearAllTokens();
        // 2. Chỉ lưu accessToken cho phiên hiện tại
        await _storageService.saveUserToken(loginResponse.accessToken);
        // 3. Đánh dấu là không "nhớ"
        await _settingsService.saveRememberMe(false);
      }
      return Right(loginResponse.user);

      // ✅ SỬA ĐỔI CHUẨN (ÁP DỤNG CHO MỌI HÀM)
    } on DioException catch (e) {
      // Nếu Interceptor đã biến nó thành Failure rồi thì dùng luôn
      if (e.error is Failure) {
        return Left(e.error as Failure);
      }

      // Fallback nếu sót
      return Left(
        ServerFailure(
          e.message ?? 'Lỗi kết nối máy chủ',
          statusCode: e.response?.statusCode,
        ),
      );
    } catch (e) {
      // Bắt các lỗi code ngu (Null check operator used on a null value...)
      return Left(UnknownFailure('Lỗi ứng dụng: $e'));
    }
  }

  @override
  Future<void> logout() async {
    await _storageService.clearAllTokens();
    await _settingsService.saveRememberMe(false);
    await _clearCaches();
  }

  Future<void> _clearCaches() async {
    await _cache.clear();
    await _persistentCache.clear();
  }

  @override
  Future<Either<Failure, AuthUser>> checkAuthStatus() async {
    final bool rememberMe = _settingsService.getRememberMe();

    if (!rememberMe) {
      // Nếu không nhớ -> coi như phiên hết hạn
      return const Left(AuthFailure('Chế độ ghi nhớ đang tắt'));
    }

    try {
      // 1. Gọi API verify token
      await _apiService.verifyToken();

      // 2. Lấy data local
      final json = await _storageService.getUserJson();
      final userData = _decodeUser(json);

      if (userData != null) {
        await _dropLegacyTokens(json!, userData);
        return Right(userData);
      }

      // Case hiếm: Có token nhưng mất data user dưới local -> Logout
      await _storageService.clearAllTokens();
      return const Left(AuthFailure('Dữ liệu người dùng không hợp lệ'));
    } on DioException catch (e) {
      // [Như]: Xử lý thông minh dựa trên loại Failure
      if (e.error is Failure) {
        final failure = e.error as Failure;

        // ⚠️ LOGIC QUAN TRỌNG:
        // Chỉ xóa token (Logout) nếu lỗi là AuthFailure (401, Token hỏng)
        // Nếu là ConnectionFailure (Mất mạng) -> KHÔNG ĐƯỢC XÓA TOKEN!
        if (failure is AuthFailure) {
          await _storageService.clearAllTokens();
        }

        return Left(failure);
      }

      // Các lỗi Dio lạ khác (không phải do Interceptor bắt) -> Logout cho an toàn
      await _storageService.clearAllTokens();
      return Left(UnknownFailure('Lỗi kiểm tra trạng thái: ${e.message}'));
    } catch (e) {
      // Lỗi code Dart (Crash) -> Logout
      await _storageService.clearAllTokens();
      return Left(UnknownFailure('Lỗi hệ thống: $e'));
    }
  }

  /// Đọc user đã lưu; null nếu chưa có hoặc dữ liệu hỏng.
  ///
  /// Bắt cả `TypeError`: `json_serializable` báo thiếu/sai kiểu field bằng
  /// lỗi cast, không có exception riêng cho dữ liệu sai.
  AuthUser? _decodeUser(String? json) {
    if (json == null || json.isEmpty) return null;
    try {
      return AuthUser.fromJson(jsonDecode(json) as Map<String, dynamic>);
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  /// Blob do bản cũ lưu là JSON của `LoginResponse`, có kèm token: ghi lại bản
  /// chỉ có user (một lần mỗi máy). Lỗi ghi chỉ log, vì user đã đọc được rồi.
  Future<void> _dropLegacyTokens(String json, AuthUser user) async {
    final stored = jsonDecode(json) as Map<String, dynamic>;
    if (!stored.containsKey('accessToken')) return;
    try {
      await _storageService.saveUserJson(jsonEncode(user.toJson()));
    } on Object catch (e) {
      AppLogger.warning(
        'Không ghi lại được user data đã bỏ token: $e',
        tag: 'AuthRepository',
      );
    }
  }
}
