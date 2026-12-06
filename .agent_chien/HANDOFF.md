<!-- Ghi đè mỗi lần dừng, khoảng 40 dòng, không phải nhật ký. Đối chiếu git log trước khi tin file này. -->

Ngày: 2026-12-06 · branch: main · commit: 3f01e4b (merge PR #30, Error Bus xong 4 PR)

## Đã xong (chi tiết: `gh pr view <số>`)
- Trước đó: `core/network`/`core/auth` (#4–#9), storage/crypto/`AuthUser` (#11/#12/#14), AGP 9 giai đoạn A (#16),
  refresh token thật (#18/#19), test quote/router/kits (#21–#25), cold start lỗi server/mạng → splash "Thử lại" (#26),
  stale result guard ở `checkAuthStatus`, message Error Bus tiếng Việt.
- Error Bus (review 2026-12-06 → 4 PR, đều merge, CI xanh):
  - #27: `ErrorCubit` `@singleton` (trước `@lazySingleton` → lỗi lúc cold start có thể không ai nghe); key dedup
    `(type, kind|statusCode)`; `ErrorEventService.emit` trả `bool` + log khi bus không có listener;
    listener `dismiss()` trước mọi `return`; bỏ nhánh `fatal AuthFailure → /login` không chạy tới.
  - #28: `severityFor` ở `core/error/error_policy.dart` (test bảng = quy ước), `@localErrors` (401 vẫn lên bus),
    `getRandomQuote` gắn `@localErrors` → hết báo 2 lần.
  - #29: `GlobalErrorListener` StatefulWidget, cờ `_dialogOpen` (một dialog tại một thời điểm), snackbar không cần
    Navigator, dialog thử lại một lần sau frame khi `navContext` null.
  - #30: lịch sử 50 quyết định (`ErrorRecord`, `ValueListenable`) + mục "Lịch sử" ở trang debug,
    `core/error/README.md` (giới hạn pub/sub → cách hạn chế), CATALOG, dòng `error/` trong `CLAUDE.md`.
  - Test 227 → 252. Đã xoá branch + worktree của 4 PR; còn `fix/network-recovery-paths` (user dặn giữ).

## Đang dở
- Error Bus chưa kiểm trên Pixel (xem GOAL). Kịch bản: timeout quote (`receiveTimeout` tạm 3 s +
  `/quotes/random?delay=5000`) → chỉ thẻ, không snackbar; trang Hồ sơ timeout → vẫn snackbar; cold start mất mạng
  (Private DNS `dns.invalid`) → DevTools Logging lọc `ErrorBus` không thấy "Bỏ event vì chưa có listener".
- `CLAUDE.md` còn 2 dòng chưa commit (lệnh `git grep` liệt kê endpoint). User nói "để sau" — đừng commit khi chưa hỏi.
  Commit sửa `CLAUDE.md` thì chỉ stage đoạn cần sửa (`git hash-object -w` + `git update-index --cacheinfo`).
- `devtools_options.yaml` và `.agent_chien/plans/` untracked. Chưa commit, chưa xoá; hỏi user.

## Bước tiếp
- Kiểm Error Bus trên Pixel. AGP 9 giai đoạn B (chờ 5 plugin bỏ KGP, cargokit bỏ `libraryVariants`; trước AGP 10).
  Play Integrity qua Play Console.

## Đã thử mà không được (bài học dài hạn ở `lessons.md`)
- Play Integrity bằng APK sideload: App Check 403 → cài qua kênh Play.
- Refresh trả 500 thật: sửa tạm `@POST('/http/500')` ở `auth_refresh_client.dart` + `build_runner`, xong `git checkout`
  cả `.dart` và `.g.dart`. Sửa tạm y hệt lần 2 thì build_runner tưởng output còn mới → đổi nhẹ input hoặc grep `.g.dart`.
- Kiểm refresh: tạm `expiresInMins: 1` ở `AuthRepositoryImpl.login`, tick "Ghi nhớ", đợi 90 s; gộp tap + chờ vào 1 lệnh adb.
- Giả lập mất mạng: Private DNS `dns.invalid` (không tắt wifi khi adb qua wifi), xong `settings delete`; lỗi hiện sau
  ~10–40 s. Timeout: DummyJSON `?delay=` tối đa 5000 ms → hạ tạm `receiveTimeout`.
- `dev.log`/`AppLogger` không hiện ở stdout `flutter run` → DevTools Logging. DevTools cần cửa sổ ≥ 1600x900.
- `gh pr merge --delete-branch` / `git checkout main` lỗi khi `CLAUDE.md` đang sửa → `git stash push CLAUDE.md` trước, `stash pop` sau.
- `flutter analyze | tail` vẫn trả 0 → chạy riêng, đọc "No issues found!". `dart format` chỉ file vừa sửa.
- Widget test stream: tạo service/cubit trong thân `testWidgets` + `addTearDown`; spinner → lặp `pump(100ms)`.
