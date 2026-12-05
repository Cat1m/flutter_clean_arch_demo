import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:reqres_in/src/kits/rust_crypto/rust_crypto_service.dart';
import 'package:reqres_in/src/core/storage/secure_storage_service.dart';

class _MockCrypto extends Mock implements RustCryptoService {}

/// "Mã hoá" giả: thêm tiền tố để thấy giá trị lưu xuống khác plaintext,
/// không cần thư viện Rust native trong unit test.
const _prefix = 'enc:';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _MockCrypto crypto;
  late SecureStorageService service;
  const raw = FlutterSecureStorage();

  // Storage lưu chuỗi mờ: không cần biết đây là JSON của model nào.
  const userJson = '{"id":1,"username":"emilys"}';

  setUp(() {
    // Mock của plugin là static: reset mỗi test để không dính dữ liệu cũ.
    FlutterSecureStorage.setMockInitialValues({});
    crypto = _MockCrypto();
    when(
      () => crypto.encrypt(any()),
    ).thenAnswer((inv) async => '$_prefix${inv.positionalArguments.first}');
    when(() => crypto.decrypt(any())).thenAnswer((inv) async {
      final payload = inv.positionalArguments.first as String;
      if (!payload.startsWith(_prefix)) throw const FormatException('bad');
      return payload.substring(_prefix.length);
    });
    service = SecureStorageService(crypto);
  });

  test('token round-trips and is stored encrypted', () async {
    await service.saveUserToken('access-1');

    expect(await service.getUserToken(), 'access-1');
    expect(await raw.read(key: 'user_token'), 'enc:access-1');
  });

  test('user data round-trips', () async {
    await service.saveUserJson(userJson);

    expect(await service.getUserJson(), userJson);
  });

  test('corrupted ciphertext reads as null and removes the key', () async {
    await raw.write(key: 'user_token', value: 'plaintext-from-old-version');

    expect(await service.getUserToken(), isNull);
    expect(await raw.containsKey(key: 'user_token'), isFalse);
  });

  test('clearAllTokens removes token, refresh token and user data', () async {
    await service.saveUserToken('a');
    await service.saveRefreshToken('r');
    await service.saveUserJson(userJson);

    await service.clearAllTokens();

    expect(await raw.readAll(), isEmpty);
  });
}
