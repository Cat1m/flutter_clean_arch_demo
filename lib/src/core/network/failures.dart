// lib/core/network/failures.dart

import 'package:equatable/equatable.dart';

/// Dart sẽ biết chính xác có bao nhiêu loại lỗi trong hệ thống.
sealed class Failure extends Equatable {
  final String message;
  final int? statusCode; // HTTP Status Code (400, 401, 500...)
  final String?
  errorCode; // Mã lỗi nghiệp vụ (ví dụ: "USER_LOCKED", "OTP_INVALID")

  const Failure(this.message, {this.statusCode, this.errorCode});

  @override
  List<Object?> get props => [message, statusCode, errorCode];

  // Không có getter `isXxx` hay `copyWith` chung: phân loại bằng
  // `switch (failure) { ServerFailure() => ... }` (compiler ép xét đủ case),
  // và mỗi subclass chỉ nhận đúng field nó có trong `copyWith`.
}

// 1. Lỗi Server (API trả về lỗi hoặc 500)
class ServerFailure extends Failure {
  const ServerFailure(super.message, {super.statusCode, super.errorCode});

  ServerFailure copyWith({
    String? message,
    int? statusCode,
    String? errorCode,
  }) {
    return ServerFailure(
      message ?? this.message,
      statusCode: statusCode ?? this.statusCode,
      errorCode: errorCode ?? this.errorCode,
    );
  }
}

/// Loại lỗi kết nối. UI và NetworkService rẽ nhánh theo giá trị này,
/// không theo nội dung [Failure.message].
enum ConnectionIssue {
  /// Server phản hồi quá chậm: thiết bị vẫn có thể đang online.
  timeout,

  /// Không tới được server (mất mạng, DNS lỗi, kết nối bị ngắt).
  offline,
}

// 2. Lỗi mạng (Timeout, No Internet) — không có statusCode/errorCode.
class ConnectionFailure extends Failure {
  const ConnectionFailure(super.message, {this.kind = ConnectionIssue.offline});

  final ConnectionIssue kind;

  @override
  List<Object?> get props => [...super.props, kind];

  ConnectionFailure copyWith({String? message, ConnectionIssue? kind}) {
    return ConnectionFailure(message ?? this.message, kind: kind ?? this.kind);
  }

  // ✅ Predefined connection failures
  static const timeout = ConnectionFailure(
    'Connection Timeout',
    kind: ConnectionIssue.timeout,
  );
  static const noInternet = ConnectionFailure('No Internet Connection');
}

// 3. Lỗi Cache (Local DB) — không có statusCode/errorCode.
class CacheFailure extends Failure {
  const CacheFailure(super.message);

  CacheFailure copyWith({String? message}) {
    return CacheFailure(message ?? this.message);
  }

  // ✅ Predefined cache failures
  static const notFound = CacheFailure('Data not found in cache');
  static const corrupted = CacheFailure('Cached data is corrupted');
  static const expired = CacheFailure('Cached data has expired');
}

// 4. Lỗi Authentication (Token hết hạn, sai pass...)
// -> Tách riêng ra để dễ handle logout ở UI
class AuthFailure extends Failure {
  const AuthFailure(super.message, {super.statusCode});

  AuthFailure copyWith({String? message, int? statusCode}) {
    return AuthFailure(
      message ?? this.message,
      statusCode: statusCode ?? this.statusCode,
    );
  }

  // ✅ Predefined auth failures
  static const unauthorized = AuthFailure('Unauthorized', statusCode: 401);
  static const tokenExpired = AuthFailure('Token expired', statusCode: 401);
  static const invalidCredentials = AuthFailure('Invalid credentials');
}

// 5. Lỗi Certificate (SSL/TLS) — không có statusCode/errorCode.
class CertificateFailure extends Failure {
  const CertificateFailure(super.message);

  CertificateFailure copyWith({String? message}) {
    return CertificateFailure(message ?? this.message);
  }

  // ✅ Predefined certificate failures
  static const badCertificate = CertificateFailure('Bad Certificate');
  static const untrusted = CertificateFailure('Untrusted Certificate');
}

/// Request bị huỷ chủ động (`CancelToken.cancel()`, vd user rời màn hình).
///
/// Không phải lỗi để báo cho user: không emit lên Error Bus, cubit nên bỏ qua
/// thay vì emit state lỗi.
class CancelledFailure extends Failure {
  const CancelledFailure([super.message = 'Request Cancelled']);

  CancelledFailure copyWith({String? message}) {
    return CancelledFailure(message ?? this.message);
  }
}

// 6. Lỗi không xác định
class UnknownFailure extends Failure {
  final Object? errorObject; // Lưu lại object lỗi gốc để debug nếu cần

  const UnknownFailure(super.message, {this.errorObject});

  UnknownFailure copyWith({String? message, Object? errorObject}) {
    return UnknownFailure(
      message ?? this.message,
      errorObject: errorObject ?? this.errorObject,
    );
  }

  @override
  List<Object?> get props => [...super.props, errorObject];
}
