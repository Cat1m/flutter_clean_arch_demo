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
- [x] Phase 1: sensors — `.gitattributes`, `tool/check_layers.dart`, hooks, CI. (plan phase-0/1 đã duyệt 2026-12-04)
- [x] `core/storage` bỏ phụ thuộc `LoginResponse` của auth: lưu token/user dạng primitive. Cần test `SecureStorageService` trước.
- [x] Tách `core/crypto` (Rust) thành kit: cần interface `CipherService` trong core để `core/storage` không gọi thẳng Rust.
- [x] Gắn tag `network` cho test badssl.com trong `test/core/network/dio_client_test.dart` (gọi mạng thật, fail chập chờn).
- [x] Review + sửa `core/network`: 10 lỗi + 6 nit. (PR #4–#9, merge commit cuối ce280bc, 2026-12-05)
- [x] Verify trên thiết bị: kịch bản timeout và refresh token thật (unit test đã có, emulator chưa tái hiện được).
- [x] Tách `LoginResponse` thành `User` + token: blob user đang lưu kèm accessToken/refreshToken, cũ đi sau khi refresh (chưa ai đọc, nhưng là bẫy). Đụng router, splash, home.
- [x] Nâng AGP ≥ 9.0.1 / Kotlin ≥ 2.3.20 (cảnh báo khi `flutter run`); AGP 9 migrate tay, làm riêng có CI kiểm build.
- [x] Cold start khi `/auth/refresh` trả 500: app về Login thay vì báo lỗi server. Xem `checkAuthStatus` xử lý `ServerFailure` từ `verifyToken`. (thấy khi kiểm PR #19)
- [x] Cold start mà refresh lỗi lần 3 (hết phiên): về Login thay vì `/session-expired`. `_expireSession` emit fatal → `AuthSessionExpired`, rồi 401 gốc về repository → `checkAuthStatus` emit `AuthInitial` ghi đè. Có từ trước PR #26. (thấy khi kiểm trên Pixel 2026-12-06)
- [ ] AGP 9 giai đoạn B: bật `android.builtInKotlin` + `android.newDsl` (bỏ `kotlin-android` ở app). Chặn bởi 5 plugin còn apply KGP (device_info_plus, firebase_ai, firebase_app_check, share_plus, shared_preferences_android: xem changelog bản mới) và cargokit dùng `libraryVariants`. Phải xong trước AGP 10.
- [x] Cải thiện Error Bus theo hướng pub/sub hiện tại: sửa lỗi (mất event lúc cold start, dedup gộp nhầm, dialog chồng, state kẹt) + hạn chế 4 nhược điểm (không buffer, event giả làm state, luồng gián tiếp, quy ước ngầm). (review 2026-12-06, PR #27–#30)
- [ ] Kiểm Error Bus trên Pixel: timeout ở quote chỉ hiện thẻ, không snackbar (`@localErrors`); Hồ sơ timeout vẫn snackbar; cold start mất mạng không có cảnh báo `ErrorBus` "chưa có listener". (từ PR #27, #28)
- Ghi chú: test badssl.com không gắn tag mà dùng cơ chế có sẵn `--dart-define=SKIP_INTEGRATION=true` (CI dùng cách này).
- Ghi chú: Phase 0 + 1 đã merge vào main qua PR #1 (merge commit ec696e8, 2026-12-04), CI xanh cả 3 job.
- Ghi chú: path `lib/src/core/ai/` ở các dòng cũ nay là `lib/src/kits/ai_translation/`.
- Ghi chú: storage bỏ `LoginResponse` qua PR #11 (adddb65), crypto thành kit `kits/rust_crypto` qua PR #12 (4d63a5e), 2026-12-05.
- Ghi chú: `LoginResponse` → `AuthUser` (không token) + token qua PR #14 (240ee7b), 2026-12-05; tên thực tế là `AuthUser` vì feature user đã có class `User`.
- Ghi chú: AGP 9.1.1 / Kotlin 2.3.21 / Gradle 9.3.1, giữ 2 opt-out, 2026-12-05 (branch chore/agp-9). KGP 2.3 bắt đổi `kotlinOptions` → `kotlin { compilerOptions }`.
- Ghi chú: refresh token thật đã kiểm trên emulator 2026-12-05 (token 1 phút): cold start, đang dùng app, đối chứng không tick "Ghi nhớ" đều đúng. Lộ 2 lỗi, sửa ở PR #18 (`expiresInMins: null` → refresh 500, 83569ca) và #19 (refresh 5xx lặp → kết thúc phiên sau 3 lần, cooldown 10 s, fbe71f2). Dòng "Verify trên thiết bị" còn phần timeout.
- Ghi chú: cold start lỗi tạm thời (5xx, mất mạng) → state `AuthCheckFailed`, splash báo lỗi + "Thử lại", không về Login (branch `fix/cold-start-server-error`, 2026-12-06). Kiểm trên Pixel 7a: refresh trỏ tạm `/http/500` của DummyJSON + token 1 phút.
- Ghi chú: kiểm trên Pixel 7a (adb wifi) 2026-12-06: timeout (`receiveTimeout` tạm 3 s + `/quotes/random?delay=5000`) → thẻ quote "Kết nối quá chậm" + snackbar, trang Hồ sơ (`/auth/me`, không cache) vẫn tải → không bị coi là mất mạng; cold start mất mạng (Private DNS `dns.invalid`) → splash "Không có kết nối mạng" sau ~10–40 s, trả DNS + Thử lại → Home. Snackbar timeout hiện chữ thô "Connection Timeout" (tiếng Anh).
- Ghi chú: `checkAuthStatus` bỏ kết quả nếu state không còn là `AuthLoading` (stale result guard), 2026-12-06. Kiểm lại trên Pixel: lần 3 → `/session-expired`. Cùng lý do, cold start khi còn "Ghi nhớ" mà mất refresh token cũng vào `/session-expired` (trước là Login).
- Ghi chú: Error Bus 2026-12-06: #27 `ErrorCubit` `@singleton` + key dedup `(type, kind|statusCode)` + `emit` trả bool; #28 `severityFor` (core/error/error_policy.dart) + `@localErrors`; #29 một dialog tại một thời điểm, snackbar không cần Navigator; #30 lịch sử 50 quyết định + `core/error/README.md` (giới hạn và cách hạn chế). Merge commit 3f01e4b, test 227 → 252.
