import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Mọi log đi qua `AppLogger` (tự tắt ở release); chỉ file đó được import
/// `dart:developer`. Test này chặn code mới quay lại gọi `dev.log` trực tiếp.
void main() {
  test('only AppLogger imports dart:developer', () {
    const allowed = 'lib/src/core/logging/app_logger.dart';

    final offenders = Directory('lib/src')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .map((f) => f.path.replaceAll(r'\', '/'))
        .where((path) => path != allowed)
        .where(
          (path) =>
              File(path).readAsStringSync().contains("import 'dart:developer'"),
        )
        .toList();

    expect(offenders, isEmpty, reason: 'dùng AppLogger thay vì dev.log');
  });
}
