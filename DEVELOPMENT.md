# Development

## Toolchain

- Flutter 3.44 or newer (Dart 3.12 or newer)
- Rust 1.85 or newer
- Flutter Rust Bridge code generator 2.13 or newer
- SQLite development libraries on Linux when using the FFI database backend

## Setup

1. Run `flutter pub get` from the repository root.
2. Run `cargo install flutter_rust_bridge_codegen` if the generator is not installed.
3. Generate bindings with `flutter_rust_bridge_codegen generate`.
4. Run the app with `flutter run -d <device>`.

On Linux, `sqflite_common_ffi` needs `libsqlite3` and its development headers. Android, iOS, and macOS use the platform SQLite plugin. Desktop paths use the application support directory so the database is stored per user.

## Architecture

- `lib/ui`: Flutter screens, responsive navigation, and design tokens.
- `lib/data`: SQLite initialization, schema version, and local task queries/mutations.
- `rust/src/domain.rs`: task and project domain types.
- `rust/src/*_engine.rs`: business rules that will be exposed through FRB as they become useful to the UI.
- `flutter_rust_bridge.yaml`: binding generation paths.

SQLite remains the immediate source of truth. New tasks are assigned to the local user and are available offline. Network synchronization is intentionally not part of this increment.
