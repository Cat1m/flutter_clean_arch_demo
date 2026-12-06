<!-- Ghi đè mỗi lần dừng, khoảng 40 dòng, không phải nhật ký. Đối chiếu git log trước khi tin file này. -->

Ngày: 2026-12-06 · branch: main · commit: c192bc7 (fix hết phiên lúc cold start)

## Đã xong (chi tiết: `gh pr view <số>`)
- PR #4–#9: review + sửa `core/network`/`core/auth` (10 lỗi + 6 nit). PR #11/#12/#14: storage hết phụ thuộc auth,
  `kits/rust_crypto` + `CipherService`, `AuthUser` (không token). PR #16: AGP 9.1.1 / Kotlin 2.3.21 / Gradle 9.3.1
  (giai đoạn A, giữ `builtInKotlin=false`, `newDsl=false`).
- PR #18: `LoginRequest`/`RefreshRequest` không gửi `expiresInMins: null` (`@JsonKey(includeIfNull: false)`).
  Trước đó refresh luôn trả 500 → refresh token chưa từng chạy trên bản thật.
- PR #19: refresh lỗi server (có response) 3 lần liên tiếp → kết thúc phiên; sau mỗi lần lỗi cooldown 10 s, 401 trong
  cooldown nhận lỗi refresh (500) chứ không phải 401 (ErrorInterceptor coi 401 là hết phiên). Mất mạng không tính.
- Emulator, token 1 phút: đang dùng app (401 → refresh 200 → retry 200, refresh token xoay vòng), cold start → Home,
  không tick "Ghi nhớ" → hết phiên; 3 lần 500 → hết phiên; "Thử lại" trong cooldown không gọi refresh. Test: 148 → 159.
- PR #21–#24: test cho quote (widget + cubit), router (`authRedirect` tách ra, test theo bảng), `kits/rust_crypto`
  (fake `RustLibApi`), `kits/pdf`. PR #25: cột Test trong `docs/CATALOG.md`. Test: 159 → 213, CI xanh cả 5.
- PR #26: cold start gặp `ServerFailure` 5xx / `ConnectionFailure` → `AuthCheckFailed`, splash báo lỗi + "Thử lại",
  không về Login (token vẫn giữ). Kiểm trên Pixel 7a (adb wifi). Test: 213 → 224.
- Kiểm trên Pixel 7a: timeout, cold start mất mạng, lần 3 → hết phiên. Lần 3 lộ race (bus `AuthSessionExpired` bị
  `checkAuthStatus` ghi đè `AuthInitial`) → sửa bằng stale result guard, push thẳng main (không PR). Test: 224 → 225.
- `GlobalErrorListener`: snackbar dùng `toShortMessage()`, dialog dùng `toDisplayMessage()` thay `failure.message`
  (trước hiện "Connection Timeout", "Internal Server Error"). Test: 225 → 227.
- Branch `fix/network-recovery-paths` (PR #4) giữ lại để học, user dặn không xoá; các branch khác đã xoá.

## Đang dở
- `CLAUDE.md` có 2 dòng chưa commit (lệnh `git grep` liệt kê endpoint). User nói "để sau" — đừng commit khi chưa hỏi.
  Commit sửa `CLAUDE.md` thì chỉ stage đoạn cần sửa (`git hash-object -w` + `git update-index --cacheinfo`).
- `devtools_options.yaml` untracked (DevTools tự tạo khi mở). Chưa commit, chưa xoá; hỏi user.

## Bước tiếp (việc còn mở trong GOAL.md)
- AGP 9 giai đoạn B: chờ 5 plugin bỏ KGP và cargokit bỏ `libraryVariants`; trước AGP 10. Play Integrity qua Play Console.

## Đã thử mà không được
- Play Integrity bằng APK sideload (`adb install`): App Check trả 403. Phải cài qua kênh Play. (từ commit ff1da98)
- Refresh trả 500 thật: sửa tạm `@POST('/http/500')` ở `auth_refresh_client.dart` + `build_runner` (DummyJSON
  `/http/<code>` trả đúng status), xong `git checkout` cả `.dart` và `.g.dart`. curl trong Bash lỗi 43 → dùng PowerShell.
- Kiểm refresh: sửa tạm `expiresInMins: 1` ở `AuthRepositoryImpl.login` (không commit), tick "Ghi nhớ", đợi 90 s.
  Thao tác emulator bằng `adb shell input tap`, nhưng chờ đọc ảnh chụp chậm hơn cooldown 10 s → gộp tap + chờ vào 1 lệnh.
- DevTools (built-in browser): cửa sổ nhỏ thì cột Address bị cắt → `resize_window` 1600x900+. Reload trang làm mất
  lịch sử Network (Logging thì còn); có lúc bảng Network không nhận click/scroll → dùng filter ở tab Logging.
- `flutter run` lần đầu: bản cài cũ khác chữ ký (release) → Flutter tự gỡ rồi cài lại, mất dữ liệu đăng nhập.
- `dev.log`/`AppLogger` không hiện ở stdout của `flutter run` → DevTools Logging, hoặc test với sink giả.
- `gh pr merge --delete-branch` / `git checkout main` lỗi khi `CLAUDE.md` đang sửa → `git stash push CLAUDE.md` trước, `stash pop` sau.
- `dart format` cả thư mục kéo theo file không liên quan → chỉ format file vừa sửa.
- `flutter analyze | tail` vẫn trả 0 nên không chặn được lệnh sau → chạy analyze riêng, đọc "No issues found!".
- Emulator kẹt `offline` khi nạp snapshot → `-no-snapshot-load`; spam `dsound` → `-no-audio`.
- Giả lập mất mạng: `adb emu network delay/speed` không có tác dụng → Private DNS `dns.invalid`, xong `settings delete`.
  adb qua wifi: không tắt wifi (mất adb), Private DNS sai vẫn giữ wifi. DNS treo nên lỗi hiện sau ~10–40 s.
- Giả lập timeout: DummyJSON `?delay=` tối đa 5000 ms (lớn hơn → 400), Dio timeout 30 s → hạ tạm `receiveTimeout`.
- Nâng Gradle/AGP: xem `rust/README.md` mục "Cargokit và Gradle 9" (Project.exec, kotlinOptions, compileSdk AAR).
- `git checkout` file `.g.dart` sau khi build_runner sinh bản sửa tạm, rồi sửa tạm lại y hệt → build_runner tưởng
  output còn mới, không sinh lại (app vẫn gọi endpoint cũ). Đổi nhẹ input (vd comment) hoặc `grep` `.g.dart` trước khi chạy.
- Widget test với stream (Error Bus): tạo service/cubit trong `setUp` → subscription ngoài zone FakeAsync,
  `tester.pump()` không giao event, test fail kể cả khi code đúng. Tạo trong thân `testWidgets` + `addTearDown`.
- Widget test có spinner: `pumpAndSettle` timeout → lặp `pump(100ms)`.
