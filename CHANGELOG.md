# Changelog

## 0.2.0 — Core Task Manager (Phase 2)

- Added multi-workspace support (create, switch, rename, soft-delete) via the workspace switcher in the shell.
- Added the local Members screen to add collaborators, update roles, and remove members.
- Added Projects management (create, edit, archive/restore, delete, icons, deadlines, progress bars) and a dedicated Project Detail screen.
- Added **Board** (Kanban drag-and-drop) and **Table** views alongside List view, plus quick search, status/priority filters, task duplication, project linking, and assignee selection.
- Enhanced the Dashboard with a task completion progress bar, upcoming deadlines, and recently updated tasks.
- Added automated SQLite persistence tests (`test/local_database_test.dart`) and Rust unit tests (`cargo test`).

## 0.1.0 — Foundation

- Added Flutter application shell with responsive navigation and system theme support.
- Added version 1 SQLite schema and the initial local workspace.
- Added Rust workspace and first domain validation rules.
- Added offline task creation, editing, soft deletion, and dashboard totals.
- Renamed visible app branding to TasKo and set Android application ID to `com.example.tasko`.
- Added the right-side Settings panel, Supabase configuration storage and connection check, and confirmed local-data deletion.
- Added the contributor function map and refreshed the README.
