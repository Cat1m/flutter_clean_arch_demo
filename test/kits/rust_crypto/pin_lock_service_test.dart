import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reqres_in/src/kits/rust_crypto/pin_lock_service.dart';
import 'package:reqres_in/src/rust/frb_generated.dart';

import '../../helpers/fake_rust_lib_api.dart';

/// Khoá 1 giá trị bằng PIN: khoá AES derive lại từ PIN mỗi lần, không lưu.
/// PIN sai → derive ra khoá sai → giải mã ném lỗi → trả null.
/// Rust thật (Argon2 + AES-GCM): `integration_test/pin_lock_test.dart`.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final rust = FakeRustLibApi();
  late PinLockService service;
  const raw = FlutterSecureStorage();

  setUpAll(() => RustLib.initMock(api: rust));

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    rust.resetCounters();
    service = PinLockService();
  });

  test('no PIN yet: isPinSet is false and reveal returns null', () async {
    expect(await service.isPinSet, isFalse);
    expect(await service.verifyPinAndReveal('123456'), isNull);
  });

  test('right PIN reveals the protected value', () async {
    await service.setPinAndProtect('123456', 'wallet-seed');

    expect(await service.isPinSet, isTrue);
    expect(await service.verifyPinAndReveal('123456'), 'wallet-seed');
  });

  test('wrong PIN returns null instead of throwing', () async {
    await service.setPinAndProtect('123456', 'wallet-seed');

    expect(await service.verifyPinAndReveal('000000'), isNull);
  });

  test('neither the PIN nor the derived key is stored', () async {
    await service.setPinAndProtect('123456', 'wallet-seed');

    final stored = (await raw.readAll()).values.join(' ');
    expect(stored, isNot(contains('123456')));
    expect(stored, isNot(contains('kdf(')));
  });

  test('resetPin removes the salt and the protected value', () async {
    await service.setPinAndProtect('123456', 'wallet-seed');

    await service.resetPin();

    expect(await service.isPinSet, isFalse);
    expect(await raw.readAll(), isEmpty);
  });

  test('setting a new PIN uses a fresh salt', () async {
    await service.setPinAndProtect('111111', 'a');
    await service.setPinAndProtect('222222', 'b');

    expect(rust.saltsGenerated, 2);
    expect(await service.verifyPinAndReveal('111111'), isNull);
    expect(await service.verifyPinAndReveal('222222'), 'b');
  });
}
