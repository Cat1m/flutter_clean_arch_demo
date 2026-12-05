<!-- Ghi đè mỗi lần dừng, khoảng 40 dòng, không phải nhật ký. Đối chiếu git log trước khi tin file này. -->

Ngày: 2026-12-05 · branch: main · commit: 4413cce (merge PR #2)

## Đã xong
- Phase 0 + Phase 1 đã merge vào main qua PR #1; branch refactor/phase-0-layout và chore/phase-1-sensors đã xoá.
  - Phase 0: 4 tầng app/ · features/ · kits/ · core/; mỗi feature một Retrofit client tự đăng ký DI;
    kits pdf + ai_translation có README "Port sang app mới"; docs/CATALOG.md.
  - Phase 1: tool/check_layers.dart (+ allowlist 3 ngoại lệ), hook pre/post/stop, CI 3 job, .gitattributes.
- CI trên GitHub xanh: analyze + check_layers + test, cargo test, build APK debug arm64.
- Emulator (flutter_emulator, API 35): login → home (quote) → profile → PDF → benchmark Rust → logout đều chạy;
  4 file integration test xanh (simple_test đã sửa để gọi thẳng greet() thay vì tìm text UI template cũ).
- Benchmark fib(32) trên emulator (x86, API 35), 2026-12-05:
  - Debug: Dart 90.27 ms, Rust 95.75 ms (Dart nhanh hơn 1.1x).
  - Release (`flutter run --release`), 3 lần: Dart 25.6–30.3 ms, Rust 8.2–11.3 ms (Rust nhanh hơn 2.4–3.1x).
  - Đúng với lesson 2026-07-08: số đo ở bản debug không phản ánh hiệu năng Rust. Emulator dao động; muốn số chuẩn thì đo máy thật.

## Đang dở

## Bước tiếp
- Nợ trong GOAL.md: `core/storage` bỏ phụ thuộc `LoginResponse`; tách `core/crypto` thành kit (cần `CipherService`).
- `flutter run` cảnh báo AGP 8.11.1 và Kotlin 2.2.20 sắp hết hỗ trợ (đề nghị AGP ≥ 9.0.1, Kotlin ≥ 2.3.20).
  AGP 9 phải migrate tay (built-in Kotlin, newDsl); nên làm riêng, có CI kiểm build.

## Đã thử mà không được
- Test Play Integrity bằng APK sideload (`adb install`): App Check trả 403. Phải cài qua kênh Play. (từ commit ff1da98)
- Hook gọi bằng `dart run` tốn ~2.2s/lần vì chạy build hooks của native assets → dùng `dart <file>` (~1.4s).
- CI: kiểm file generated bằng `git status` toàn repo bị fail vì `flutter pub get` trên Linux sinh lại
  GeneratedPluginRegistrant của macos → chỉ kiểm `lib/`. `flutter analyze` trên CI quét cả `rust_builder/`
  (cargokit vendored, chưa pub get) → đã exclude trong analysis_options.yaml.
- Emulator kẹt ở `offline` khi nạp snapshot → cold boot `-no-snapshot-load`; spam lỗi `dsound` → chạy `-no-audio`.
