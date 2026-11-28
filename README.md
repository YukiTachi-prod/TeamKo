# TasKo

TasKo is a local-first task manager for students working on projects together. It helps people organize tasks, deadlines, responsibilities, and progress without requiring an account or an internet connection.

The app is built with Flutter, Material 3, Riverpod, and GoRouter. SQLite is the local source of truth. A Rust core is being added for domain rules, with Flutter Rust Bridge configured for bindings. Supabase is a planned optional sync service; local task management does not depend on it.

## Current features

- Create, edit, and soft-delete tasks locally.
- Set task status, priority, and due date.
- Review tasks assigned to the local user.
- View dashboard totals backed by SQLite.
- Use responsive navigation and system light/dark themes.
- Open Settings in a right-side panel, save Supabase project configuration, and test the Auth endpoint.
- Delete local app data after confirming in a dialog.

Project management, the remaining task views, and cloud synchronization are still in development.

## Run locally

1. Install Flutter 3.44+ and Rust 1.85+.
2. Run `flutter pub get` from the repository root.
3. On Linux, install SQLite development libraries for the FFI backend.
4. Run `flutter run -d <device>`.

To regenerate Rust bindings, install Flutter Rust Bridge codegen and run `flutter_rust_bridge_codegen generate` from the repository root.

## Project map

See [functionmap.md](functionmap.md) for app entry points, routes, state providers, database operations, and Rust modules. See [DEVELOPMENT.md](DEVELOPMENT.md) for toolchain and architecture notes.
