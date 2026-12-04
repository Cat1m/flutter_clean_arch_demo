<!-- Tối đa 1 trang. Việc cần làm: chỉ đánh dấu [x], không xóa hay viết lại item; đổi hướng thì sửa Mục tiêu và nói với user. -->

## Mục tiêu
Repo demo Clean Architecture Flutter, dashboard showcase tính năng (Rust FFI, PIN/Argon2, PDF, Firebase AI). (từ CLAUDE.md, commit b58bf91)

## Không làm

## Xong khi

## Việc cần làm
- [ ] Test Play Integrity thật qua Play Console (Internal testing / Internal app sharing). (từ lib/src/core/ai/README.md §3.3)
- [ ] Xoá `debugPrint` tạm ở `firebase_ai_translation_service.dart` sau khi App Check chạy được. (từ lib/src/core/ai/README.md:129)
- [x] Cập nhật CLAUDE.md: bỏ `AuthEventService` (đã thay bằng Error Bus), thêm `core/error/`, `core/logging/`. (từ login_cubit.dart:23)
