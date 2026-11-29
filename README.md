# TasKo

TasKo is a local-first task manager for students working on projects together. It helps people organize tasks, deadlines, responsibilities, and progress without requiring an account or an internet connection.

The app is built with Flutter, Material 3, Riverpod, and GoRouter. SQLite is the local source of truth. A Rust core is being added for domain rules, with Flutter Rust Bridge configured for bindings. Supabase is a planned optional sync service; local task management does not depend on it.

## Current features

- Manage multiple local workspaces (create, switch, rename, delete) without an account.
- Manage local workspace members and roles, and assign tasks to teammates.
- Create, edit, archive, and delete projects with icons, priorities, deadlines, and completion progress.
- Create, edit, duplicate, and soft-delete tasks with status, priority, due date, project, assignees, tags, subtasks, comments, and activity history.
- Switch between **List**, **Board** (Kanban drag-and-drop), and **Table** task views with search, sorting, extended filters (status, priority, deadline, assignee, project, tags), and saved views.
- Use the integrated **Calendar** (Month and Week views) to inspect deadlines, create tasks on specific dates, and reschedule by dragging or picking a new date.
- View a SQLite-backed Dashboard with totals, completion progress, upcoming deadlines, and recently updated tasks.
- Configure optional Supabase connection details in Settings, or reset local data.
- Use responsive navigation and system light/dark themes.

Supabase authentication, shared workspace permissions, and cloud synchronization are planned for upcoming phases.

## Run locally

1. Install Flutter 3.44+ and Rust 1.85+.
2. Run `flutter pub get` from the repository root.
3. On Linux, install SQLite development libraries for the FFI backend.
4. Run `flutter run -d <device>`.

To run automated tests:
- `flutter test`
- `cargo test`

To regenerate Rust bindings, install Flutter Rust Bridge codegen and run `flutter_rust_bridge_codegen generate` from the repository root.

## Project map

See [functionmap.md](functionmap.md) for app entry points, routes, state providers, database operations, and Rust modules. See [DEVELOPMENT.md](DEVELOPMENT.md) for toolchain and architecture notes.
