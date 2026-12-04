import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:reqres_in/src/rust/api/simple.dart';
import 'package:reqres_in/src/rust/frb_generated.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => await RustLib.init());

  // Smoke test cho FFI: gọi thẳng hàm Rust, không phụ thuộc UI của app
  // (bản template cũ tìm text "Hello, Tom!" trên màn hình demo đã bị thay).
  test('Can call rust function', () {
    expect(greet(name: 'Tom'), 'Hello, Tom!');
  });
}
