import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reqres_in/src/kits/rust_crypto/rust_crypto_service.dart';
import 'package:reqres_in/src/rust/frb_generated.dart';

import '../../helpers/fake_rust_lib_api.dart';

/// File riêng: `FlutterSecureStorage.setMockInitialValues` thay nền tảng vĩnh
/// viễn cho cả isolate và không giả được lỗi đọc. Ở đây giữ nền tảng mặc định
/// (MethodChannel) và cho channel ném lỗi khi đọc, như Keystore bị đổi/hỏng.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  final rust = FakeRustLibApi();
  final written = <String, String>{};

  setUpAll(() => RustLib.initMock(api: rust));

  setUp(() {
    written.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          final args = call.arguments as Map<Object?, Object?>;
          switch (call.method) {
            case 'read':
              throw PlatformException(code: 'BadPaddingException');
            case 'write':
              written[args['key']! as String] = args['value']! as String;
              return null;
          }
          return null;
        });
  });

  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null),
  );

  test(
    'unreadable stored key is replaced by a new one instead of crashing',
    () async {
      final service = RustCryptoService();

      final payload = await service.encrypt('hello');

      expect(rust.keysGenerated, 1);
      expect(written['local_encryption_key'], 'key-1');
      expect(await service.decrypt(payload), 'hello');
    },
  );
}
