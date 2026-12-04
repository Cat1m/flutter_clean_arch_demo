<!-- Ghi đè mỗi lần dừng, khoảng 40 dòng, không phải nhật ký. Đối chiếu git log trước khi tin file này. -->

Ngày: 2026-12-04 · branch: chore/phase-1-sensors (tách từ refactor/phase-0-layout) · commit: xem `git log -1`

## Đã xong
- Phase 0 (branch refactor/phase-0-layout): 4 tầng app/ · features/ · kits/ · core/; mỗi feature một Retrofit client
  tự đăng ký DI; giải thể shared/; kits pdf + ai_translation có README "Port sang app mới"; docs/CATALOG.md.
  Kiểm: analyze sạch, 54 test xanh, `flutter build apk --debug` xanh (cả Rust).
- Phase 1 (branch chore/phase-1-sensors): .gitattributes, tool/check_layers.dart (+ allowlist 3 ngoại lệ),
  hook pre/post/stop (đã thấy chạy thật trong phiên: chặn sửa injection.config.dart, tự format), CI 3 job.
  Kiểm tại máy: các bước của job dart đều xanh (74 test, 6 skip).

## Đang dở
- Chưa push 2 branch; CI chưa chạy lần nào trên GitHub.
- Chưa chạy app trên thiết bị thật / emulator (máy không có device Android lúc làm), chưa chạy integration test.

## Bước tiếp
- Push branch → xem CI. Job android có thể cần chỉnh lần đầu (NDK / target Rust trên runner).
- Chạy app: login → home (quote) → profile (PIN) → pdf demo → benchmark → logout; integration test từng file.
- Nợ còn lại trong GOAL.md: core/storage bỏ LoginResponse, tách core/crypto thành kit.

## Đã thử mà không được
- Test Play Integrity bằng APK sideload (`adb install`): App Check trả 403. Phải cài qua kênh Play. (từ commit ff1da98)
- Hook gọi bằng `dart run` tốn ~2.2s/lần vì chạy build hooks của native assets → dùng `dart <file>` (~1.4s).
