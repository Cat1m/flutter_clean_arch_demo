<!-- Ghi đè mỗi lần dừng, khoảng 40 dòng, không phải nhật ký. Đối chiếu git log trước khi tin file này. -->

Ngày: 2026-12-05 · branch: chore/agp-9 (PR mở, chưa merge) · main: 4fb0f23

## Đã xong (chi tiết: `gh pr view <số>`)
- PR #4–#9: review + sửa `core/network`/`core/auth` (10 lỗi + 6 nit).
- PR #11: `core/storage` lưu user dạng chuỗi JSON, hết phụ thuộc auth. PR #12: `core/crypto` → `kits/rust_crypto`,
  core chỉ biết interface `CipherService`. PR #14: `AuthUser` (không token) thay `LoginResponse`, home nhận primitive,
  xoá route `/home`. Allowlist `check_layers` còn 1 ngoại lệ có chủ đích (`home → quote/presentation`). Test: 75 → 148.
- `chore/agp-9`: AGP 9.1.1, Kotlin 2.3.21, Gradle 9.3.1, google-services 4.6.0; vẫn `builtInKotlin=false`,
  `newDsl=false`. Hết 3 cảnh báo cũ của Flutter. Vá cargokit (`ExecOperations`) và compileSdk module Rust 33 → 36.
  Emulator: 4 integration test xanh, bản release login → PDF → benchmark (Rust 10.9 ms) → logout OK.
- Branch `fix/network-recovery-paths` (PR #4) giữ lại để học, user dặn không xoá; các branch khác đã xoá.

## Đang dở
- `CLAUDE.md` có 2 dòng chưa commit (lệnh `git grep` liệt kê endpoint). User nói "để sau" — đừng commit khi chưa hỏi.
  Commit sửa `CLAUDE.md` thì chỉ stage đoạn cần sửa (`git hash-object -w` + `git update-index --cacheinfo`).

## Bước tiếp (việc còn mở trong GOAL.md)
- Verify trên thiết bị: timeout và refresh token thật (`expiresInMins` nhỏ khi login để token hết hạn sớm).
- AGP 9 giai đoạn B (bật `builtInKotlin` + `newDsl`): chờ 5 plugin bỏ KGP và cargokit bỏ `libraryVariants`; trước AGP 10.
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
- Nâng Gradle: `./gradlew wrapper --gradle-version X` fail vì project phải cấu hình bằng Gradle cũ với AGP mới
  → sửa `distributionUrl` trước rồi mới chạy lệnh wrapper. Lệnh gradlew tạo `android/build/` (không bị ignore) → xoá.
- Gradle 9 xoá `Project.exec()`; KGP 2.3 coi `kotlinOptions { jvmTarget = "11" }` là lỗi; AGP 9 kiểm AAR metadata
  nên module Rust compileSdk 33 fail (xem `rust/README.md` mục "Cargokit và Gradle 9").
- Kiểm "cài đè" trên emulator: build APK từ `main` (`--target-platform android-x64`), login, rồi `adb install -r` bản mới.
  Lần mở đầu sau khi cài có thể kẹt splash >25s → chụp lại sau, hoặc mở lần hai.
