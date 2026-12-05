import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:reqres_in/src/core/crypto/rust_crypto_service.dart';
import 'package:reqres_in/src/core/storage/secure_storage_service.dart';
import 'package:reqres_in/src/features/auth/data/models/auth_models.dart';

class _MockCrypto extends Mock implements RustCryptoService {}

/// "Mã hoá" giả: thêm tiền tố để thấy giá trị lưu xuống khác plaintext,
/// không cần thư viện Rust native trong unit test.
const _prefix = 'enc:';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _MockCrypto crypto;
  late SecureStorageService service;
  const raw = FlutterSecureStorage();

  const user = LoginResponse(
    id: 1,
    username: 'emilys',
    email: 'emily@example.com',
    firstName: 'Emily',
    lastName: 'Johnson',
    gender: 'female',
    image: 'https://example.com/a.png',
    accessToken: 'access',
    refreshToken: 'refresh',
  );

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
    await service.saveUserData(user);

    expect(await service.getUserData(), user);
  });

  test('corrupted ciphertext reads as null and removes the key', () async {
    await raw.write(key: 'user_token', value: 'plaintext-from-old-version');

    expect(await service.getUserToken(), isNull);
    expect(await raw.containsKey(key: 'user_token'), isFalse);
  });

  test('clearAllTokens removes token, refresh token and user data', () async {
    await service.saveUserToken('a');
    await service.saveRefreshToken('r');
    await service.saveUserData(user);

    await service.clearAllTokens();

    expect(await raw.readAll(), isEmpty);
  });
}
