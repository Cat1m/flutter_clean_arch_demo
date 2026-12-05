<!-- Ghi đè mỗi lần dừng, khoảng 40 dòng, không phải nhật ký. Đối chiếu git log trước khi tin file này. -->

Ngày: 2026-12-05 · branch: main · commit: ce280bc (merge PR #9)

## Đã xong
- Review + sửa `core/network` (và `core/auth` liên quan): 10 lỗi + 6 nit, qua PR #4–#9, CI xanh cả 3 job mỗi PR.
  - #4 phục hồi khi offline (circuit breaker 5s, half-open), 403 ≠ hết phiên, refresh qua Dio `bare`.
  - #5 snackbar lỗi login tự tắt. #6 `TokenRefresher` (core) + nhiều 401 chỉ refresh 1 lần.
  - #7 `ConnectionFailure.kind` (timeout ≠ offline), `CancelledFailure`, lọc body lỗi HTML/dài.
  - #8 retry chỉ method idempotent (`@retryable` cho POST), `Retry-After`, emit Error Bus 1 lần; cache best-effort, SWR theo TTL, xoá cache khi login/logout.
  - #9 nit: `Envelope` đọc số chịu lỗi, bỏ `Failure.is*`/`copyWith` chung, log qua `AppLogger` (+ test chặn `dart:developer`),
    `LoggerInterceptor` che password/token, race `checkConnectivity`, xoá `AuthType.apiKey`.
- Test: 75 → 141 (`flutter test --dart-define=SKIP_INTEGRATION=true`). Helper `test/helpers/fake_server.dart` (Dio adapter giả).
- Branch `fix/network-recovery-paths` (PR #4) giữ lại để học, user dặn không xoá; các branch khác đã xoá.
- Benchmark fib(32) emulator 2026-12-05: debug Dart 90 ms / Rust 96 ms; release Dart 26–30 ms / Rust 8–11 ms.

## Đang dở
- `CLAUDE.md` có 2 dòng chưa commit (lệnh `git grep` liệt kê endpoint). User nói "để sau" — đừng commit khi chưa hỏi.

## Bước tiếp
- Chưa verify trên thiết bị: kịch bản timeout (emulator không làm chậm mạng được) và refresh token thật
  (token DummyJSON sống 60 phút; đổi `expiresInMins` nhỏ khi login để thử).
- Retry và cache có test nhưng chưa feature nào dùng (CATALOG ghi rõ).
- Nợ trong GOAL.md: `core/storage` bỏ `LoginResponse`; tách `core/crypto` thành kit (cần `CipherService`).
- AGP 8.11.1 / Kotlin 2.2.20 sắp hết hỗ trợ (đề nghị AGP ≥ 9.0.1, Kotlin ≥ 2.3.20); AGP 9 migrate tay, làm riêng.

## Đã thử mà không được
- Test Play Integrity bằng APK sideload (`adb install`): App Check trả 403. Phải cài qua kênh Play. (từ commit ff1da98)
- Hook gọi bằng `dart run` tốn ~2.2s/lần → dùng `dart <file>` (~1.4s).
- CI: kiểm generated bằng `git status` toàn repo fail (GeneratedPluginRegistrant macos) → chỉ kiểm `lib/`;
  `rust_builder/` exclude khỏi analyze.
- Emulator kẹt `offline` khi nạp snapshot → `-no-snapshot-load`; spam `dsound` → `-no-audio`.
- Giả lập mất mạng: `adb emu network delay/speed` không có tác dụng → Private DNS `dns.invalid`
  (`settings put global private_dns_mode hostname` + `private_dns_specifier dns.invalid`), xong `settings delete` để trả lại.
- `dart format lib/src/core test/core` kéo theo file không liên quan vào commit → chỉ format file vừa sửa.
- `gh pr merge --delete-branch` không về được main khi `CLAUDE.md` đang sửa → `git stash push CLAUDE.md` trước, `stash pop` sau.
- `dev.log`/`AppLogger` không hiện ở stdout của `flutter run` → xem bằng DevTools Logging, hoặc test với sink giả.
- Widget test có spinner: `pumpAndSettle` timeout, `pump(1s)` một lần không chạy animation → lặp `pump(100ms)`.
