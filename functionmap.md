# TasKo Function Map

This document maps user-facing behavior to the files that own it, so contributors can find the right entry point without searching the whole repository.

## App startup and navigation

| Concern | Entry point | What it owns |
| --- | --- | --- |
| Startup | `lib/main.dart` | Initializes Flutter, opens SQLite, injects `LocalDatabase` into Riverpod, then starts `TasKoApp`. |
| App title and routes | `lib/taskspace_app.dart` | Material app setup, system theme mode, GoRouter route table, and page destinations. |
| Desktop navigation | `lib/ui/app_shell.dart` | Persistent desktop sidebar and navigation destinations. |
| Compact navigation | `lib/ui/app_shell.dart` | App bar and bottom navigation for narrow layouts. There is no navigation sidebar drawer; Settings opens separately from the right. |
| Colors and surfaces | `lib/ui/theme.dart` | Material 3 light/dark themes, shared surface colors, and squircle card shape. |

## Screens and interactions

| Feature | Files | Main behavior |
| --- | --- | --- |
| Home dashboard | `lib/ui/dashboard_page.dart` | Reads summary metrics from Riverpod and displays the four dashboard totals in a 2×2 grid. |
| My Tasks | `lib/ui/task_list_page.dart` | Loads tasks assigned to the local user; opens task create/edit and delete interactions. |
| Task editor | `lib/ui/task_editor_dialog.dart` | Validates and saves task title, description, status, priority, and due date. |
| Settings panel | `lib/ui/settings_panel.dart` | Opens from the right; saves Supabase URL/public key, checks the Auth health endpoint, disconnects configuration, and confirms local-data deletion. |
| Projects, Calendar, Members, Settings | `lib/taskspace_app.dart` → `lib/ui/placeholder_page.dart` | Routes exist; these feature screens are placeholders while later phases are built. |

## Local data and state

| Concern | File | Main API or data |
| --- | --- | --- |
| SQLite setup | `lib/data/local_database.dart` | `LocalDatabase.open`, database path, foreign-key setup, schema version, and initial local workspace/user. |
| Schema | `lib/data/local_database.dart` | Version 1 tables for users, workspaces, members, projects, tasks, assignees, comments, tags, activity, notifications, and sync metadata/outbox. |
| Dashboard state | `lib/data/local_database.dart` | `dashboardSummaryProvider` → `loadDashboardSummary()`. |
| Task-list state | `lib/data/local_database.dart` | `taskListProvider(assignedToMe)` → `loadTasks()`. |
| Task writes | `lib/data/local_database.dart` | `createTask()`, `updateTask()`, and `deleteTask()`; task and assignee creation is transactional, deletion uses a tombstone. |
| Delete local data | `lib/data/local_database.dart`, `lib/ui/settings_panel.dart` | `clearLocalData()` transaction clears the local records and seeds a fresh personal workspace after confirmation. |
| Database injection | `lib/data/local_database.dart` | `localDatabaseProvider`, overridden during startup in `lib/main.dart`. |
| Settings persistence | `lib/ui/settings_panel.dart` | SharedPreferences stores the project URL, public client key, and last successful connection-check date. |

SQLite is the immediate source of truth. Task reads and writes work locally. Tables for projects, collaboration, and synchronization are schema foundations; their full application flows are not implemented yet.

## Rust core and bindings

| Concern | File | Main behavior |
| --- | --- | --- |
| Rust crate | `rust/Cargo.toml`, `rust/src/lib.rs` | Core crate and module exports. |
| Bridge API | `rust/src/api.rs` | Functions intended for Flutter Rust Bridge generation. |
| Task/project types | `rust/src/domain.rs` | Task statuses and priorities. |
| Task rules | `rust/src/task_engine.rs` | Valid task status transitions. |
| Validation | `rust/src/validation.rs`, `rust/src/project_engine.rs` | Task-title and project-name validation. |
| Binding paths | `flutter_rust_bridge.yaml` | Rust input, Rust root, and generated Dart output directory. |

Generated FRB bindings have not been checked in yet. Regenerate them with `flutter_rust_bridge_codegen generate` after the code generator is installed.

## Platform identity

- User-visible name: **TasKo**.
- Android application ID: `com.example.tasko` in `android/app/build.gradle.kts`.
- Flutter package identifier and local database filename still use `taskspace` as internal names; they are not user-visible app titles.

## Common change paths

- Add a route: edit the route table in `lib/taskspace_app.dart`, then add or update the destination in `lib/ui/app_shell.dart`.
- Add task fields: update the SQLite schema and task model/queries in `lib/data/local_database.dart`, then expose the field in `lib/ui/task_editor_dialog.dart` and `lib/ui/task_list_page.dart`.
- Add a dashboard metric: update `DashboardSummary` and `loadDashboardSummary()` in `lib/data/local_database.dart`, then add its cell in `lib/ui/dashboard_page.dart`.
- Add a Rust operation: implement it in the relevant `rust/src` module, expose it from `rust/src/api.rs`, then regenerate FRB bindings.
