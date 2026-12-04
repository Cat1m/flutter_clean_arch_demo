<!-- Ghi đè mỗi lần dừng, khoảng 40 dòng, không phải nhật ký. Đối chiếu git log trước khi tin file này. -->

Ngày: 2026-12-04 · branch: main · commit: f937fab

## Đã xong
- ADR Error Bus xong cả Lần 1 và Lần 2: có `core/error/`, `AuthEventService` đã bị xoá. (từ docs/plans/2026-03-19-core-error-bus.md, login_cubit.dart:23)
- f937fab: nâng AGP 8.11.1, Kotlin 2.2.20, exclude thư mục platform khỏi analyzer. (từ commit f937fab)
- Set up `.agent_chien/` bằng `cs repo init --role owner`.

## Đang dở

## Bước tiếp

## Đã thử mà không được
- Test Play Integrity bằng APK sideload (`adb install`): App Check trả 403. Phải cài qua kênh Play. (từ commit ff1da98)
