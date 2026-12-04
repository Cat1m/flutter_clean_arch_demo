<!-- Mỗi bài học 1 dòng: - YYYY-MM-DD — lỗi gì → làm gì thay. Chỉ thêm dòng; quá ~50 dòng thì gom lại (lần duy nhất được sửa dòng cũ). -->

- 2026-07-08 — Benchmark ở `flutter run` debug thấy Rust chậm hơn Dart (cargokit build Rust unoptimized) → đo bằng `flutter run --release`. (từ commit 2ee473d, rust/README.md)
- 2026-07-08 — Hàm Rust nặng (Argon2, benchmark) mà đánh `#[frb(sync)]` sẽ chặn UI thread → chỉ sync hàm nhanh (AES-GCM, sinh key/salt). (từ rust/README.md)
- 2026-07-08 — Chạy gộp `flutter test integration_test/` dễ lỗi kết nối → chạy từng file. (từ rust/README.md:101)
- 2026-07-08 — APK sideload: Play Integrity sinh token được nhưng App Check trả 403 "App attestation failed", rồi SDK backoff "Too many attempts" (không phải lỗi mới) → test qua Internal testing / Internal app sharing. (từ commit ff1da98, lib/src/core/ai/README.md §3.3)
- 2026-07-08 — Keystore key bị thu hồi làm đọc secure storage lỗi mãi → bật `resetOnError` trong `AndroidOptions`. (từ commit e4ed6f2)
- 2026-12-04 — Retrofit client là abstract class nên `@lazySingleton` thôi thì injectable báo "is abstract and can not be registered" → thêm `@factoryMethod` trên `factory X(Dio dio)`. (từ commit d763c84)
- 2026-12-04 — CI kiểm file generated bằng `git status` toàn repo fail vì `flutter pub get` trên Linux sinh lại GeneratedPluginRegistrant của macos → chỉ kiểm `lib/`. (từ commit 0fdf6d3)
- 2026-12-04 — `flutter analyze` trên CI quét `rust_builder/` (cargokit có pubspec riêng, chỉ pub get khi build Rust) → exclude trong analysis_options.yaml. (từ commit 9e08869)
- 2026-12-04 — Hook gọi `dart run tool/...` chạy build hooks native assets mỗi lần (~2.2s) → gọi `dart tool/...` (~1.4s). (từ commit 26d012d)
- 2026-12-04 — Emulator kẹt `offline` khi nạp snapshot → `-no-snapshot-load`; console spam `dsound` khi thiết bị âm thanh đổi → `-no-audio`.
