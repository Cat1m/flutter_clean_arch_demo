import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reqres_in/src/kits/rust_crypto/rust_crypto_service.dart';
import 'package:reqres_in/src/rust/frb_generated.dart';

import '../../helpers/fake_rust_lib_api.dart';

/// Khoá master AES: sinh 1 lần, lưu secure storage, cache trong bộ nhớ.
/// Rust thật: `integration_test/crypto_test.dart`.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final rust = FakeRustLibApi();
  const raw = FlutterSecureStorage();

  // initMock chỉ gọi được 1 lần mỗi isolate (mỗi file test là 1 isolate).
  setUpAll(() => RustLib.initMock(api: rust));

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    rust.resetCounters();
  });

  test('first encrypt generates a master key and stores it', () async {
    final service = RustCryptoService();

    final payload = await service.encrypt('hello');

    expect(rust.keysGenerated, 1);
    expect(await raw.read(key: 'local_encryption_key'), 'key-1');
    expect(await service.decrypt(payload), 'hello');
  });

  test('later calls never generate a second key', () async {
    final service = RustCryptoService();

    await service.encrypt('a');
    await service.encrypt('b');
    await service.decrypt(await service.encrypt('c'));

    expect(rust.keysGenerated, 1);
  });

  test(
    'a new instance reads the stored key (data survives app restart)',
    () async {
      final payload = await RustCryptoService().encrypt('token');

      final afterRestart = RustCryptoService();

      expect(await afterRestart.decrypt(payload), 'token');
      expect(rust.keysGenerated, 1);
    },
  );

  test('payload made with another key fails to decrypt', () async {
    FlutterSecureStorage.setMockInitialValues({'local_encryption_key': 'old'});

    // SecureStorageService bắt lỗi này và xoá key hỏng (xem test của storage).
    await expectLater(
      RustCryptoService().decrypt('other-key|secret'),
      throwsA(isA<StateError>()),
    );
  });
}
