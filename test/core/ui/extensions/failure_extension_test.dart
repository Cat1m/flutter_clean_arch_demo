import 'package:flutter_test/flutter_test.dart';
import 'package:reqres_in/src/core/network/failures.dart';
import 'package:reqres_in/src/core/ui/extensions/failure_extension.dart';

void main() {
  test('403 shows the no-permission message', () {
    const failure = ServerFailure('Forbidden', statusCode: 403);

    expect(
      failure.toDisplayMessage(),
      'Bạn không có quyền truy cập tài nguyên này.',
    );
  });

  test('timeout kind shows slow-connection message whatever the text', () {
    const failure = ConnectionFailure(
      'Request took too long',
      kind: ConnectionIssue.timeout,
    );

    expect(
      failure.toDisplayMessage(),
      'Kết nối quá chậm. Vui lòng kiểm tra mạng và thử lại.',
    );
  });

  test('offline kind shows no-network message whatever the text', () {
    const failure = ConnectionFailure('Không thể kết nối Firebase AI');

    expect(
      failure.toDisplayMessage(),
      'Không có kết nối mạng. Vui lòng kiểm tra và thử lại.',
    );
  });

  test('cancelled request has a quiet message', () {
    expect(const CancelledFailure().toDisplayMessage(), 'Yêu cầu đã bị huỷ.');
    expect(const CancelledFailure().shouldShowDialog, isFalse);
    expect(const CancelledFailure().shouldRetry, isFalse);
  });

  test('unmapped 5xx shows a generic server message', () {
    const failure = ServerFailure('Server Error (504)', statusCode: 504);

    expect(
      failure.toDisplayMessage(),
      'Lỗi máy chủ (504). Vui lòng thử lại sau.',
    );
  });
}
