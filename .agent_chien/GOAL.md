<!-- Tối đa 1 trang. Việc cần làm: chỉ đánh dấu [x], không xóa hay viết lại item; đổi hướng thì sửa Mục tiêu và nói với user. -->

## Mục tiêu
Repo demo Clean Architecture Flutter, dashboard showcase tính năng (Rust FFI, PIN/Argon2, PDF, Firebase AI). (từ CLAUDE.md, commit b58bf91)

## Không làm

## Xong khi

## Việc cần làm
- [ ] Test Play Integrity thật qua Play Console (Internal testing / Internal app sharing). (từ lib/src/core/ai/README.md §3.3)
- [ ] Xoá `debugPrint` tạm ở `firebase_ai_translation_service.dart` sau khi App Check chạy được. (từ lib/src/core/ai/README.md:129)
- [x] Cập nhật CLAUDE.md: bỏ `AuthEventService` (đã thay bằng Error Bus), thêm `core/error/`, `core/logging/`. (từ login_cubit.dart:23)
- [x] Phase 0: tổ chức lại folder (app/ · features/ · kits/ · core/), mỗi feature một client, CATALOG. (branch refactor/phase-0-layout)
- [ ] Phase 1: sensors — `.gitattributes`, `tool/check_layers.dart`, hooks, CI. (plan phase-0/1 đã duyệt 2026-12-04)
- [ ] `core/storage` bỏ phụ thuộc `LoginResponse` của auth: lưu token/user dạng primitive. Cần test `SecureStorageService` trước.
- [ ] Tách `core/crypto` (Rust) thành kit: cần interface `CipherService` trong core để `core/storage` không gọi thẳng Rust.
- [x] Gắn tag `network` cho test badssl.com trong `test/core/network/dio_client_test.dart` (gọi mạng thật, fail chập chờn).
- Ghi chú: test badssl.com không gắn tag mà dùng cơ chế có sẵn `--dart-define=SKIP_INTEGRATION=true` (CI dùng cách này).
- Ghi chú: Phase 1 đã code xong trên branch chore/phase-1-sensors; còn chờ push để CI chạy lần đầu trên GitHub.
- Ghi chú: path `lib/src/core/ai/` ở các dòng cũ nay là `lib/src/kits/ai_translation/`.
