import 'package:reqres_in/src/core/error/error_severity.dart';
import 'package:reqres_in/src/core/network/failures.dart';

/// Quy ước Error Bus: [failure] lên bus ở mức nào, `null` = không lên bus
/// (cubit/repository tự hiện lỗi). Bảng đầy đủ ở `error_policy_test.dart`.
///
/// - [ConnectionFailure] → warning (snackbar)
/// - [AuthFailure] → fatal (LoginCubit listen → GoRouter redirect)
/// - [CertificateFailure], [ServerFailure] 500/503 → critical (dialog)
/// - Các loại khác → null (lỗi nghiệp vụ, huỷ request, cache...)
ErrorSeverity? severityFor(Failure failure) => switch (failure) {
  ConnectionFailure() => ErrorSeverity.warning,
  AuthFailure() => ErrorSeverity.fatal,
  CertificateFailure() => ErrorSeverity.critical,
  ServerFailure(statusCode: 500 || 503) => ErrorSeverity.critical,
  _ => null,
};
