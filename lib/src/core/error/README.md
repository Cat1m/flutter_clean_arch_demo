# Error Bus module

Lỗi **xuyên app** (mất mạng, hết phiên, server 5xx) đi qua một bus chung để hiện một lần, ở một chỗ.
Lỗi **nghiệp vụ** (sai mật khẩu, không tìm thấy...) ở lại feature cubit, không lên bus.
Thiết kế gốc: `docs/plans/2026-03-19-core-error-bus.md`.

## Luồng

```
ErrorInterceptor ─┐                             ┌─▶ ErrorCubit (dedup 3s, lịch sử 50) ─▶ GlobalErrorListener
TokenInterceptor ─┼─▶ ErrorEventService ────────┤                                         (snackbar / dialog)
cubit (opt-in)   ─┘   (broadcast stream)        └─▶ LoginCubit (fatal AuthFailure → /session-expired)
```

| Bên phát | Khi nào |
|---|---|
| `core/network/error_interceptor.dart` | Mọi lỗi HTTP, trừ lần thử bên trong vòng retry |
| `core/auth/interceptors/token_interceptor.dart` | Refresh thất bại → hết phiên (fatal `AuthFailure`) |
| `debug_error_bus_page.dart` | Nút test trong trang debug |

| Bên nhận | Làm gì |
|---|---|
| `ErrorCubit` | Dedup theo `(loại failure, kind \| statusCode)`, ghi lịch sử, emit `ErrorReceived` |
| `GlobalErrorListener` | info/warning → snackbar; critical/fatal → dialog (một dialog tại một thời điểm) |
| `features/auth/.../login_cubit.dart` | fatal `AuthFailure` → `AuthSessionExpired` → router về `/session-expired` |

## Quy ước: lỗi nào lên bus

| Failure | Severity | UI |
|---|---|---|
| `ConnectionFailure` (offline, timeout) | warning | snackbar |
| `AuthFailure` (401) | fatal | LoginCubit redirect |
| `CertificateFailure`, `ServerFailure` 500/503 | critical | dialog |
| còn lại (4xx, cache, cancel, unknown) | — | không lên bus, feature tự xử lý |

Map này nằm ở phía bên phát (interceptor). Màn hình đã có UI lỗi riêng thì tắt bus cho endpoint đó
để khỏi báo hai lần (`AuthFailure` vẫn luôn lên bus).

## Giới hạn đã biết và cách hạn chế

| Giới hạn (bản chất pub/sub) | Hạn chế |
|---|---|
| Broadcast stream không buffer: chưa ai nghe thì event mất | `ErrorCubit` là `@singleton`, tạo cùng DI trước `checkAuthStatus()`. `emit()` trả `false` và log `ErrorBus` khi bus không có listener. Giới hạn: có `LoginCubit` nghe thì vẫn trả `true` |
| `ErrorReceived` là event giả làm state | Listener gọi `dismiss()` ngay đầu, trước mọi nhánh `return` |
| Luồng gián tiếp, khó lần theo | Mỗi quyết định (`shown`/`deduped`) log tag `ErrorBus` kèm `source`; trang debug hiện 50 event gần nhất |
| Dedup theo thời gian có thể nuốt lỗi khác | Key gồm `kind`/`statusCode`, không chỉ `runtimeType` |

## Debug

- DevTools → Logging, lọc `ErrorBus`: thấy event bị bỏ vì chưa có listener, `shown`/`deduped`.
- Trang debug (`DebugErrorBusPage`): nút emit từng severity, mục "Lịch sử".
