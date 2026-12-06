# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Build & Development Commands

```bash
# Install dependencies
flutter pub get

# Code generation (DI, models, API clients, env) — run after changing annotated files
flutter pub run build_runner build --delete-conflicting-outputs

# Run the app
flutter run

# Run analysis
flutter analyze

# Layer dependency rules (app → features → kits → core); exceptions in tool/layer_allowlist.dart
dart tool/check_layers.dart

# Run tests (SKIP_INTEGRATION skips the group that hits badssl.com over the network)
flutter test
flutter test --dart-define=SKIP_INTEGRATION=true
flutter test test/path/to/specific_test.dart

# Run integration tests — one file at a time on a device/emulator (running the whole folder hits connection errors)
flutter test integration_test/crypto_test.dart

# Regenerate Rust FFI bindings (after modifying rust/src/)
flutter_rust_bridge_codegen generate
```

## Architecture

This repo is a showcase **and a reference repo**: new apps pull individual pieces from it. `docs/CATALOG.md` lists every
core module, kit and feature with its dependencies and verified toolchain; keep it in sync when adding or moving one.

`lib/src/` has four tiers. **Dependencies point one way: `app/ → features/ → kits/ → core/`.**

- **`app/`** — App composition. `app/router/app_router.dart` is the only place that knows every feature.
- **`features/<f>/`** — Screens. **New features copy the layout of `features/quote/`** (the exemplar):
  - `data/datasources/<f>_client.dart` — the feature's own Retrofit client, self-registered with `@lazySingleton` + `@factoryMethod`
  - `data/models/` — Freezed DTOs
  - `repository/` — abstract `<F>Repository` + `<F>RepositoryImpl` (mix in `BaseRepository`, use `safeApiCall`)
  - `presentation/cubit/` (cubit + state in separate files), `presentation/pages/`, `presentation/widgets/`
  - `test/features/quote/` mirrors it: repository impl, cubit (`bloc_test`), widget per state — copy these as the starting tests
- **`kits/`** — Optional capabilities (`pdf`, `ai_translation`), each portable as a whole folder with its own DI module
  and a README "Port sang app mới" section.
- **`core/`** — What every app needs. Must not import `features/`, `kits/` or `app/`.

Rules: cubits depend on repository interfaces (and core services), never on clients. Presentation never imports
`data/datasources/` or `*_repository_impl.dart`. A feature never imports another feature's `data/` or `repository/`.
Known exceptions: `home` composes other features' presentation (it gets the user's name/avatar as primitives from the router);
`core/di/injection.config.dart` is generated and imports everything.

## Core Modules (`lib/src/core/`)

- **`di/`** — GetIt + Injectable. Everything registered via annotations; `register_module.dart` only wires third-party and network objects. Access with `getIt<T>()`.
- **`network/`** — Dio client with interceptor chain (order matters): Auth → Token → Logger → Error. `Failure` is a sealed class hierarchy (`ServerFailure`, `ConnectionFailure`, `AuthFailure`, `CacheFailure`, `UnknownFailure`).
- **`auth/`** — Bearer token auth. `TokenInterceptor` handles 401→refresh→retry; the backend's refresh API sits behind the `TokenRefresher` interface (implemented by `features/auth` as `AuthTokenRefresher`). Refresh and retry run on the `@Named('bare')` Dio (no interceptors) to avoid loops and a `QueuedInterceptor` deadlock; concurrent 401s refresh once. Session expiration goes through the Error Bus (fatal `AuthFailure`), which `LoginCubit` listens to.
- **`error/`** — App-wide Error Bus: `ErrorEventService` stream → `ErrorCubit` (dedups by failure type + kind/statusCode within 3s, keeps the last 50 decisions for the debug page) → `GlobalErrorListener` maps severity to UI (snackbar/dialog/redirect). Cross-cutting errors (offline, session expired, 5xx) go here; business errors stay in feature cubits. Known limits and mitigations: `core/error/README.md`; design: `docs/plans/2026-03-19-core-error-bus.md`.
- **`logging/`** — `AppLogger`, the single logging entry point (no `print`/`debugPrint`).
- **`navigation/`** — Router helpers: `StreamListenable` (lets GoRouter listen to `LoginCubit`), `CustomDialogPage`, `rootNavigatorKey`. The routes themselves live in `app/router/`.
- **`env/`** — Uses `envied` package. Secrets in `.env` file (git-ignored), accessed via generated `Env` class.
- **`storage/`** — `SecureStorageService` (tokens, encrypted via the `CipherService` interface the app registers) and `SettingsService` (SharedPreferences).
- **`ui/`** — App theme (light/dark) + `ThemeCubit`, colors, text styles, dimensions, shared widgets, `FailureExtension` (failure → user message).

## Kits (`lib/src/kits/`)

- **`pdf/`** — PDF generation/viewing with domain/infrastructure/presentation layers. `pdf` package + Syncfusion viewer. See its README.
- **`rust_crypto/`** — `RustCryptoService` (AES-256-GCM, registered as `CipherService` for `core/storage`) and `PinLockService` (PIN + Argon2 key derivation). See its README and `rust/README.md`.
- **`ai_translation/`** — `TranslationService` backed by Firebase AI Logic (Gemini). Requires Firebase project + App Check — see its README.

## Key Patterns

- **Error handling:** `Either<Failure, T>` from `dartz`. Repositories return `Left(failure)` or `Right(data)`. Cubits fold results into sealed state classes.
- **State:** Sealed classes (`AuthInitial`, `AuthLoading`, `AuthSuccess`, `AuthFailure`, `AuthSessionExpired`). Use Equatable.
- **Models:** Freezed for immutability + `copyWith`. JSON via `json_serializable`. API clients via Retrofit annotations.
- **Auth annotations:** Custom `@noAuth` and `@userToken` decorators on API endpoints control auth header behavior.

## Code Generation

Five generators are active — after modifying annotated classes, always run `build_runner`:
- **injectable** → `injection.config.dart` (DI container)
- **freezed** → `.freezed.dart` (model equality/copyWith)
- **json_serializable** → `.g.dart` (JSON serialization)
- **retrofit_generator** → `.g.dart` (HTTP clients)
- **envied_generator** → `env.g.dart` (environment variables)

## Rust Integration

`flutter_rust_bridge` bridges Rust code (`rust/src/`) to Dart (`lib/src/rust/`). Build handled by `cargokit` in `rust_builder/`. Config in `flutter_rust_bridge.yaml`. Full docs, structure, and gotchas: `rust/README.md`.

Three demo features live here: AES-256-GCM encryption for `SecureStorageService`, PIN+Argon2 key derivation (`PinLockService`), and a Dart-vs-Rust Fibonacci benchmark (`/rust-benchmark`).

**Important:** `cargokit` builds Rust in the same profile as Flutter — `flutter run` (debug) builds Rust unoptimized, so Rust can appear *slower* than Dart there. Only `flutter run --release` reflects real Rust performance. Also: never mark a slow Rust function `#[frb(sync)]` (blocks the Dart UI thread) — only fast functions (AES-GCM, key/salt generation) should be sync; anything CPU-heavy (Argon2, benchmarks) should stay async.

## Guards (hooks + CI)

`.claude/settings.json` runs `tool/hooks/claude_hook.dart`: **pre** blocks hand edits to generated files (`*.g.dart`,
`*.freezed.dart`, `*.config.dart`, `lib/src/rust/**`, `firebase_options.dart`), `.env` and signing files — regenerate
instead; **post** runs `dart format` on the edited file; **stop** runs `flutter analyze` + `check_layers` when Dart
files changed. CI (`.github/workflows/ci.yaml`) also fails when `build_runner` output differs from what is committed.

## Lint Rules

`analysis_options.yaml` enforces strict mode: no implicit casts, no implicit dynamics, `prefer_single_quotes`, `require_trailing_commas`. Comments are in Vietnamese.
<!-- cs:chien -->
@.agent_chien/GOAL.md
@.agent_chien/HANDOFF.md
<!-- /cs:chien -->
