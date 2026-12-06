import 'package:flutter_test/flutter_test.dart';
import 'package:reqres_in/src/core/error/error_policy.dart';
import 'package:reqres_in/src/core/error/error_severity.dart';
import 'package:reqres_in/src/core/network/failures.dart';

void main() {
  // Bảng quy ước Error Bus: loại lỗi nào lên bus, ở mức nào. null = không
  // lên bus, cubit/repository tự hiện lỗi.
  final cases = <(String, Failure, ErrorSeverity?)>[
    (
      'ConnectionFailure offline',
      ConnectionFailure.noInternet,
      ErrorSeverity.warning,
    ),
    (
      'ConnectionFailure timeout',
      ConnectionFailure.timeout,
      ErrorSeverity.warning,
    ),
    ('AuthFailure 401', AuthFailure.unauthorized, ErrorSeverity.fatal),
    (
      'CertificateFailure',
      CertificateFailure.badCertificate,
      ErrorSeverity.critical,
    ),
    (
      'ServerFailure 500',
      const ServerFailure('x', statusCode: 500),
      ErrorSeverity.critical,
    ),
    (
      'ServerFailure 503',
      const ServerFailure('x', statusCode: 503),
      ErrorSeverity.critical,
    ),
    ('ServerFailure 400', const ServerFailure('x', statusCode: 400), null),
    ('ServerFailure 404', const ServerFailure('x', statusCode: 404), null),
    ('CacheFailure', CacheFailure.notFound, null),
    ('CancelledFailure', const CancelledFailure(), null),
    ('UnknownFailure', const UnknownFailure('x'), null),
  ];

  group('severityFor', () {
    for (final (name, failure, expected) in cases) {
      test('$name → ${expected?.name ?? 'không lên bus'}', () {
        expect(severityFor(failure), expected);
      });
    }
  });
}
