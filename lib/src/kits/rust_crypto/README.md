# Rust Crypto Kit

Mã hoá native bằng Rust qua `flutter_rust_bridge`:

- `RustCryptoService`: AES-256-GCM, cài đặt `CipherService` của `core/storage` (mã hoá thêm 1 lớp cho
  token/user trước khi ghi vào `flutter_secure_storage`). Khoá master sinh ngẫu nhiên 1 lần, lưu ở key
  `local_encryption_key`.
- `PinLockService`: khoá 1 giá trị bằng PIN 6 số, khoá AES derive từ PIN qua Argon2id, không lưu PIN.

> **verified:** Flutter 3.47.8 · AGP 9.1.1 · Kotlin 2.3.21 · Gradle 9.3.1 · flutter_rust_bridge 2.11.1 · 2026-12-05
> **Demo dùng kit:** đăng nhập có "ghi nhớ" (token mã hoá), ví khoá PIN ở `/profile` (`PinLockedWalletTile`).
> Chi tiết phần Rust, cách thêm hàm, gotcha hiệu năng: [`rust/README.md`](../../../../rust/README.md).

---

## 0. Port sang app mới (checklist)

1. Chép thư mục `lib/src/kits/rust_crypto/`, đổi `package:reqres_in/` thành package của app.
2. Chép phần Rust (kit không chạy được nếu thiếu):
   - `rust/` (crate, gồm `src/api/crypto.rs`, `src/api/kdf.rs` và module bên dưới),
   - `rust_builder/` (cargokit) và khai báo trong `pubspec.yaml`:
     `rust_lib_<app>: { path: rust_builder }`, `flutter_rust_bridge: 2.11.1`,
   - `flutter_rust_bridge.yaml`, rồi chạy `flutter_rust_bridge_codegen generate` để sinh `lib/src/rust/`.
3. Toolchain: Rust (`rustup`), Android NDK, `rustup target add` cho các ABI build (xem `rust/README.md`).
   Với Gradle 9 / AGP 9: chép `rust_builder/` **của repo này** (đã vá cargokit, xem mục "Cargokit và Gradle 9"
   trong `rust/README.md`), giữ `android.newDsl=false`.
4. `main.dart`: gọi `await RustLib.init();` **trước** `configureDependencies()` và trước mọi lần đọc storage.
5. DI: `RustCryptoService` được đánh `@LazySingleton(as: CipherService)`, `PinLockService` là `@lazySingleton`.
   App dùng injectable chỉ cần chạy `build_runner`.
6. Phụ thuộc vào `core/`: `core/storage/cipher_service.dart` (interface) và `core/logging/app_logger.dart`.
7. Kiểm tra:
   - Unit test (không cần thiết bị, chạy trên CI): chép `test/kits/rust_crypto/` và `test/helpers/fake_rust_lib_api.dart`.
     Rust được thay bằng bản giả qua `RustLib.initMock`, nên chỉ kiểm logic phía Dart (khoá master, PIN sai, reset).
   - Rust thật: `flutter test integration_test/crypto_test.dart -d <device>` và `pin_lock_test.dart` (từng file một).

### App không dùng Rust

`core/storage` vẫn cần **một** `CipherService`. Không lấy kit này thì tự đăng ký bản dựa hoàn toàn vào
Keystore/Keychain của `flutter_secure_storage`:

```dart
@LazySingleton(as: CipherService)
class PlainCipherService implements CipherService {
  @override
  Future<String> encrypt(String plaintext) async => plaintext;

  @override
  Future<String> decrypt(String payload) async => payload;
}
```

## Lưu ý

- **Quên đăng ký `CipherService`:** GetIt không báo lúc khởi động mà báo khi lần đầu tạo `SecureStorageService`
  (thường là request đầu tiên đi qua `AuthInterceptor`).
- **Đổi bản cài đặt `CipherService` trên app đã phát hành:** dữ liệu cũ không giải mã được. `SecureStorageService`
  tự xoá key hỏng nên app không crash, nhưng user bị đăng xuất một lần.
- **Hiệu năng:** `flutter run` debug build Rust không tối ưu; đo bằng `--release`. Hàm nặng (Argon2) phải async,
  không đánh `#[frb(sync)]`.
