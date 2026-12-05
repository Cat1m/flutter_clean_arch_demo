<!-- Ghi đè mỗi lần dừng, khoảng 40 dòng, không phải nhật ký. Đối chiếu git log trước khi tin file này. -->

Ngày: 2026-12-05 · branch: main · commit: 240ee7b (merge PR #14)

## Đã xong
- Review + sửa `core/network` (và `core/auth` liên quan): 10 lỗi + 6 nit, PR #4–#9. Chi tiết từng PR: `gh pr view <số>`.
- PR #11: `core/storage` hết phụ thuộc `LoginResponse`. `SecureStorageService.saveUserJson/getUserJson` lưu chuỗi;
  `AuthRepositoryImpl` tự encode/decode, JSON hỏng → `AuthFailure('Dữ liệu người dùng không hợp lệ')` + xoá token.
  Có characterization test cho `SecureStorageService` (mock plugin bằng `FlutterSecureStorage.setMockInitialValues`).
- PR #12: `core/crypto` → `kits/rust_crypto`. Core định nghĩa `core/storage/cipher_service.dart`;
  `RustCryptoService` đăng ký `@LazySingleton(as: CipherService)`. README kit có mẫu `PlainCipherService` cho app không dùng Rust.
- PR #14: `AuthUser` (freezed, không token) thay `LoginResponse` từ repository trở lên (`AuthSuccess(user)`, splash, router).
  Blob cũ có token vẫn đọc được, lần đọc đầu ghi lại bản sạch (`_dropLegacyTokens`). `HomePage(displayName, avatarUrl)`
  nhận primitive từ router; route `/home` (crash khi deep link vì `state.extra`) đã xoá.
- Allowlist `check_layers` còn 1 ngoại lệ có chủ đích: `home → quote/presentation`. Test: 75 → 148.
- Emulator 2026-12-05: cài đè bản mới lên app đang đăng nhập (ghi nhớ, blob cũ có token) vẫn vào thẳng Home;
  ví PIN đặt/sai/đúng OK; integration test `crypto_test`, `pin_lock_test` xanh.
- Branch `fix/network-recovery-paths` (PR #4) giữ lại để học, user dặn không xoá; các branch khác đã xoá.

## Đang dở
- `CLAUDE.md` có 2 dòng chưa commit (lệnh `git grep` liệt kê endpoint). User nói "để sau" — đừng commit khi chưa hỏi.
  Commit sửa `CLAUDE.md` thì chỉ stage đoạn cần sửa (`git hash-object -w` + `git update-index --cacheinfo`).

## Bước tiếp (việc còn mở trong GOAL.md)
- Verify trên thiết bị: timeout và refresh token thật (`expiresInMins` nhỏ khi login để token hết hạn sớm).
- AGP 8.11.1 / Kotlin 2.2.20 sắp hết hỗ trợ (đề nghị AGP ≥ 9.0.1, Kotlin ≥ 2.3.20); AGP 9 migrate tay, làm riêng.
- Play Integrity thật qua Play Console.

## Đã thử mà không được
- Play Integrity bằng APK sideload (`adb install`): App Check trả 403. Phải cài qua kênh Play. (từ commit ff1da98)
- Hook gọi bằng `dart run` tốn ~2.2s/lần → dùng `dart <file>` (~1.4s).
- CI: kiểm generated bằng `git status` toàn repo fail (GeneratedPluginRegistrant macos) → chỉ kiểm `lib/`;
  `rust_builder/` exclude khỏi analyze.
- Emulator kẹt `offline` khi nạp snapshot → `-no-snapshot-load`; spam `dsound` → `-no-audio`.
- Giả lập mất mạng: `adb emu network delay/speed` không có tác dụng → Private DNS `dns.invalid`, xong `settings delete`.
- `dart format` cả thư mục kéo theo file không liên quan → chỉ format file vừa sửa.
- `gh pr merge --delete-branch` / `git checkout main` lỗi khi `CLAUDE.md` đang sửa → `git stash push CLAUDE.md` trước, `stash pop` sau.
- `dev.log`/`AppLogger` không hiện ở stdout của `flutter run` → DevTools Logging, hoặc test với sink giả.
- Widget test có spinner: `pumpAndSettle` timeout → lặp `pump(100ms)`.
- Đổi path import bằng `sed` làm sai thứ tự import (`directives_ordering`); `flutter analyze | tail` vẫn trả 0
  nên không chặn được lệnh sau → chạy analyze riêng, đọc dòng "No issues found!" trước khi push.
- Kiểm "cài đè" trên emulator: build APK từ `main` (`--target-platform android-x64`), login, rồi `adb install -r` bản mới.
  Lần mở đầu sau khi cài có thể kẹt splash >25s → chụp lại sau, hoặc mở lần hai.
