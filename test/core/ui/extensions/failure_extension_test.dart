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
}
