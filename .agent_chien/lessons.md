<!-- Mỗi bài học 1 dòng: - YYYY-MM-DD — lỗi gì → làm gì thay. Chỉ thêm dòng; quá ~50 dòng thì gom lại (lần duy nhất được sửa dòng cũ). -->

- 2026-07-08 — Benchmark ở `flutter run` debug thấy Rust chậm hơn Dart (cargokit build Rust unoptimized) → đo bằng `flutter run --release`. (từ commit 2ee473d, rust/README.md)
- 2026-07-08 — Hàm Rust nặng (Argon2, benchmark) mà đánh `#[frb(sync)]` sẽ chặn UI thread → chỉ sync hàm nhanh (AES-GCM, sinh key/salt). (từ rust/README.md)
- 2026-07-08 — Chạy gộp `flutter test integration_test/` dễ lỗi kết nối → chạy từng file. (từ rust/README.md:101)
- 2026-07-08 — APK sideload: Play Integrity sinh token được nhưng App Check trả 403 "App attestation failed", rồi SDK backoff "Too many attempts" (không phải lỗi mới) → test qua Internal testing / Internal app sharing. (từ commit ff1da98, lib/src/core/ai/README.md §3.3)
- 2026-07-08 — Keystore key bị thu hồi làm đọc secure storage lỗi mãi → bật `resetOnError` trong `AndroidOptions`. (từ commit e4ed6f2)
