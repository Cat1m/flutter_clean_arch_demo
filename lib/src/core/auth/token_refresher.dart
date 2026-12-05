import 'package:dio/dio.dart';

/// Làm mới access token bằng refresh token.
///
/// Core chỉ định nghĩa hợp đồng; feature auth cài đặt theo API của backend
/// (path, body, mã lỗi nào là "bị từ chối"). App mới khi port `core/auth`
/// phải đăng ký một implementation: `@LazySingleton(as: TokenRefresher)`.
abstract interface class TokenRefresher {
  Future<RefreshResult> refresh(String refreshToken);
}

/// Kết quả refresh. Sealed để [TokenInterceptor] phải xử lý đủ mọi trường hợp.
sealed class RefreshResult {
  const RefreshResult();
}

/// Có token mới. [refreshToken] null khi server không xoay vòng refresh token.
class RefreshSucceeded extends RefreshResult {
  const RefreshSucceeded({required this.accessToken, this.refreshToken});

  final String accessToken;
  final String? refreshToken;
}

/// Server từ chối refresh token (hết hạn, bị thu hồi) → phiên đã hết.
class RefreshRejected extends RefreshResult {
  const RefreshRejected();
}

/// Không refresh được vì lỗi tạm thời (mất mạng, 5xx) → phiên có thể vẫn còn.
/// Lỗi server (có response) lặp lại nhiều lần thì [TokenInterceptor] vẫn kết
/// thúc phiên, để user không kẹt mãi.
class RefreshUnavailable extends RefreshResult {
  const RefreshUnavailable(this.error);

  final DioException error;
}
