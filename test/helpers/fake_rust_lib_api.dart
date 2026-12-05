import 'package:mocktail/mocktail.dart';
import 'package:reqres_in/src/rust/frb_generated.dart';

/// Bản Rust giả bằng Dart cho unit test (gắn qua `RustLib.initMock`): đủ để test
/// logic phía Dart của `kits/rust_crypto` mà không cần build Rust hay thiết bị.
///
/// "Mã hoá" = `tag(khoá)|plaintext`; giải mã bằng khoá khác thì ném lỗi, giống AES-GCM
/// báo sai auth tag. Rust thật vẫn được kiểm bằng integration test.
class FakeRustLibApi extends Mock implements RustLibApi {
  int keysGenerated = 0;
  int saltsGenerated = 0;

  void resetCounters() {
    keysGenerated = 0;
    saltsGenerated = 0;
  }

  @override
  String crateApiCryptoGenerateKey() => 'key-${++keysGenerated}';

  @override
  String crateApiKdfGenerateSalt() => 'salt-${++saltsGenerated}';

  @override
  Future<String> crateApiKdfDeriveKey({
    required String pin,
    required String saltB64,
  }) async => 'kdf($pin,$saltB64)';

  /// Dấu vết của khoá (giống auth tag): kiểm được khoá đúng/sai mà bản mã
  /// không chứa khoá.
  static String _tag(String keyB64) => 'tag${keyB64.hashCode}|';

  @override
  String crateApiCryptoEncrypt({
    required String keyB64,
    required String plaintext,
  }) => '${_tag(keyB64)}$plaintext';

  @override
  String crateApiCryptoDecrypt({
    required String keyB64,
    required String payloadB64,
  }) {
    final prefix = _tag(keyB64);
    if (!payloadB64.startsWith(prefix)) {
      throw StateError('aead::Error (auth tag mismatch)');
    }
    return payloadB64.substring(prefix.length);
  }
}
