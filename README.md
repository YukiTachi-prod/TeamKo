# TeamKo

TeamKo is a local-first task manager for students working on projects together. It helps people organize tasks, deadlines, responsibilities, and progress without requiring an account or an internet connection.

The app is built with Flutter, Material 3, Riverpod, and GoRouter. SQLite is the local source of truth. A Rust core is being added for domain rules, with Flutter Rust Bridge configured for bindings. Supabase is a planned optional sync service; local task management does not depend on it.

## Current features

- Manage multiple **Local** and **Online** workspaces (create, switch, rename, delete) without requiring an account.
- Manage **Online** workspace members by **UUID** (with copyable UUIDs, roles, and task assignment); local workspaces stay private to the device with member addition hidden.
- Create, edit, archive, and delete projects with icons, priorities, deadlines, and completion progress.
- Create, edit, duplicate, and soft-delete tasks with status, priority, due date, project, assignees, tags, subtasks, comments, and activity history.
- Switch between **List**, **Board** (Kanban drag-and-drop), and **Table** task views with search, sorting, extended filters (status, priority, deadline, assignee, project, tags), and saved views.
- Use the integrated **Calendar** (Month and Week views) to inspect deadlines, create tasks on specific dates, and reschedule by dragging or picking a new date.
- View a SQLite-backed Dashboard with totals, completion progress, upcoming deadlines, and recently updated tasks.
- Configure optional Supabase connection details in Settings, deploy the PostgreSQL schema & RLS policies from [supabase/schema.sql](supabase/schema.sql), or reset local data.
- Use responsive navigation, customizable theme mode (System/Light/Dark), and accent colors.

Supabase authentication (Phase 4) and cloud/realtime synchronization (Phase 5) are next.

## Run locally

1. Install Flutter 3.44+ and Rust 1.85+.
2. Run `flutter pub get` from the repository root.
3. On Linux, install SQLite development libraries for the FFI backend.
4. Run `flutter run -d <device>`.

To run TeamKo in a browser, run `flutter run -d chrome` or build it with
`flutter build web`. Web task data is stored locally in the browser using
IndexedDB; browser data is separate from the data stored by desktop and mobile
installations. The web build uses SQLite's WebAssembly worker, initialized by
`dart run sqflite_common_ffi_web:setup`.

To run automated tests:
- `flutter test`
- `cargo test`

To regenerate Rust bindings, install Flutter Rust Bridge codegen and run `flutter_rust_bridge_codegen generate` from the repository root.

## Project map

See [functionmap.md](functionmap.md) for app entry points, routes, state providers, database operations, and Rust modules. See [DEVELOPMENT.md](DEVELOPMENT.md) for toolchain and architecture notes.
