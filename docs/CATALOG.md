# Catalog: các phần lấy được sang app mới

Repo này vừa là showcase vừa là **repo tham khảo**. Khi dựng app mới, cho AI đọc file này trước để chọn phần cần
lấy, rồi đọc README của phần đó (mục "Port sang app mới") để chép đúng.

**Luật phụ thuộc:** `app/ → features/ → kits/ → core/`. Phần nào nằm càng thấp càng dễ lấy riêng.
Cột "Phụ thuộc trong repo" là những thứ phải chép kèm. Cột "Test": thư mục `test/` mirror `lib/src/`, chép phần
nào thì chép thư mục test tương ứng; test chạy trên CI, không cần thiết bị trừ dòng ghi "integration".

Toolchain đã build xanh lần cuối: **Flutter 3.47.8 · AGP 9.1.1 · Kotlin 2.3.21 · Gradle 9.3.1 · 2026-12-05** (còn opt-out `android.builtInKotlin=false`,
`android.newDsl=false`; lý do ghi trong `android/gradle.properties`).
Model có thể đề xuất version mới hơn; giữ version dưới đây trừ khi bạn chủ động nâng.

## Core: nền mọi app cần (`lib/src/core/`)

| Phần | Đường dẫn | Làm gì | Package chính | Phụ thuộc trong repo | Tài liệu | Test |
|---|---|---|---|---|---|---|
| Network | `core/network/` | `DioClient` + interceptor (Auth → Token → Logger → Error), `Failure` sealed, `BaseRepository` (safeApiCall + 3 chiến lược cache), `RetryInterceptor` (tắt mặc định; chỉ retry method idempotent, POST cần `@retryable`). Retry và cache có test nhưng chưa feature nào dùng; dùng cache thì logout/login phải xoá (xem `AuthRepositoryImpl`). `LoggerInterceptor` (chỉ bật ở debug) che password/token trong body, query, URL | `dio ^5.9.0`, `dartz`, `connectivity_plus ^7.0.0` | `core/error`, `core/logging` | doc comment trong code | `test/core/network/`: interceptor, retry, cache, envelope, che secret trong log |
| Auth (token) | `core/auth/` | `@noAuth`/`@userToken`, `TokenInterceptor` 401 → refresh → retry (nhiều 401 cùng lúc chỉ refresh một lần) | `dio` | `core/network`, `core/storage`, `core/error`, `core/logging`; ⚠️ app phải đăng ký một `TokenRefresher` theo API refresh của backend (mẫu: `features/auth/repository/auth_token_refresher.dart`) | `core/auth/token_refresher.dart`, `CLAUDE.md` | `test/core/auth/`: 401 → refresh → retry, 401 đồng thời, refresh 5xx lặp (chạy cùng `ErrorInterceptor`) |
| Error Bus | `core/error/` | Lỗi xuyên app (offline, hết phiên, 5xx) → `ErrorCubit` (lọc trùng 3s theo loại + kind/statusCode, lịch sử 50 event) → `GlobalErrorListener` (snackbar, một dialog tại một thời điểm) | `flutter_bloc ^9.1.1` | `core/network`, `core/navigation`, `core/logging`, `core/di` | `core/error/README.md`, `docs/plans/2026-03-19-core-error-bus.md` | `test/core/error/`: lọc trùng, phát event, lịch sử, listener (snackbar/dialog), trang debug |
| Logging | `core/logging/` | `AppLogger`, điểm log duy nhất | — | — | `core/logging/README.md` | `test/tool/no_direct_dev_log_test.dart`: cấm `dev.log` ngoài `AppLogger` |
| Storage | `core/storage/` | `SecureStorageService` (token, user dạng chuỗi JSON do feature tự encode; mã hoá thêm qua `CipherService`), `SettingsService` | `flutter_secure_storage ^9.2.4`, `shared_preferences ^2.5.3` | `core/logging`; ⚠️ app phải đăng ký một `CipherService` (repo này: kit Rust crypto; không dùng Rust thì xem mẫu `PlainCipherService` trong README kit) | `core/storage/cipher_service.dart` | `test/core/storage/`: mã hoá qua `CipherService` giả, key hỏng tự xoá |
| UI | `core/ui/` | Theme sáng/tối, design token, widget dùng chung, `ThemeCubit`, `FailureExtension` | `google_fonts ^6.3.2` | `core/network` (Failure) | — | `test/core/ui/`: chỉ `FailureExtension`; ⚠️ widget dùng chung chưa có test |
| Navigation | `core/navigation/` | `StreamListenable` (GoRouter nghe cubit), `CustomDialogPage`, `rootNavigatorKey` | `go_router` | — | — | `test/core/navigation/`: mỗi event notify 1 lần, dispose huỷ subscription |
| Env | `core/env/` | `envied`, đọc `.env` (bị gitignore; mẫu ở `.env.example`) | `envied ^1.3.1` | — | — | — |
| DI | `core/di/` | GetIt + injectable; `injection.config.dart` là file generated | `get_it`, `injectable` | — | — | CI chạy `build_runner` và báo lỗi nếu file sinh khác bản commit |

## Kits: khả năng tuỳ chọn (`lib/src/kits/`)

| Kit | Đường dẫn | Làm gì | Package chính | Phụ thuộc trong repo | Native/config | Test | Trạng thái |
|---|---|---|---|---|---|---|---|
| PDF | `kits/pdf/` | Tạo, xem, chia sẻ PDF; tiếng Việt, ảnh, QR, bảng | `pdf ^3.11.3`, `printing`, `syncfusion_flutter_pdfviewer ^32.1.22` | `core/logging` | font Roboto trong `assets/fonts/` | `test/kits/pdf/`: ghi file, font tiếng Việt nạp từ assets, nhiều/một trang | ✅ verified 2026-12-04 · [README](../lib/src/kits/pdf/README.md) |
| Rust crypto | `kits/rust_crypto/` | `RustCryptoService` (AES-256-GCM, cài đặt `CipherService`), `PinLockService` (PIN + Argon2) | `flutter_rust_bridge 2.11.1`, cargokit | `core/storage` (`CipherService`), `core/logging` | `rust/`, `rust_builder/`, `flutter_rust_bridge.yaml`, `lib/src/rust/`, Rust + NDK, `RustLib.init()` trong `main` | `test/kits/rust_crypto/` + `test/helpers/fake_rust_lib_api.dart` (Rust giả qua `RustLib.initMock`); Rust thật: integration `crypto_test`, `pin_lock_test` | ✅ verified 2026-12-05 · [README](../lib/src/kits/rust_crypto/README.md) |
| AI translation | `kits/ai_translation/` | Dịch qua Gemini bằng Firebase AI Logic, không lộ API key | `firebase_ai ^3.13.1`, `firebase_app_check ^0.4.5` | `core/network` (Failure) | Firebase project, App Check, `flutterfire configure` | — (cần Firebase thật) | ⚠️ debug OK, Play Integrity thật chưa verify · [README](../lib/src/kits/ai_translation/README.md) |

## Features: màn hình demo (`lib/src/features/`)

Layout chuẩn: `data/{datasources,models}` · `repository/` (interface + impl) · `presentation/{cubit,pages,widgets}`.
**Feature mẫu để chép khi tạo feature mới: `quote`.**

| Feature | Route | Minh hoạ | Test |
|---|---|---|---|
| `auth` | `/`, `/login`, `/session-expired` | Login, remember me, kiểm tra phiên, hết phiên qua Error Bus. Tách DTO `LoginResponse` thành `AuthUser` (không token, lưu và đưa lên UI) + token ở key riêng | cubit, repository, refresher, JSON request, login view, splash |
| `user` | `/profile` | Gọi API có token, ô ví khoá bằng PIN (Rust Argon2) | cubit, repository |
| `quote` | (trong home) | **Feature mẫu**: client riêng → repository → cubit, dịch bằng kit AI | cubit, repository, widget theo từng state: **chép cả `test/features/quote/` làm mẫu** |
| `home` | `/` khi đã đăng nhập | Dashboard ghép các feature khác | widget |
| `pdf_demo` | `/pdf-test` | Dùng kit PDF tạo CV | widget |
| `benchmark` | `/rust-benchmark` | So sánh Fibonacci Dart và Rust | integration |

## App (`lib/src/app/`)

| Phần | Đường dẫn | Ghi chú | Test |
|---|---|---|---|
| Router | `app/router/app_router.dart` | GoRouter + redirect theo `LoginCubit` (logic ở hàm thuần `authRedirect`). Tầng duy nhất được biết mọi feature | `test/app/router/auth_redirect_test.dart`: bảng 5 trạng thái × 4 trang |

## Integration test (`integration_test/`)

`crypto_test.dart`, `pin_lock_test.dart`, `benchmark_test.dart`, `simple_test.dart`: chạy **từng file** trên thiết bị
thật/emulator, không chạy gộp cả thư mục.
