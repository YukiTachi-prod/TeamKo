# TasKo Function Map

This document maps user-facing behavior to the files that own it, so contributors can find the right entry point without searching the whole repository.

## App startup and navigation

| Concern | Entry point | What it owns |
| --- | --- | --- |
| Startup | `lib/main.dart` | Initializes Flutter, opens SQLite, injects `LocalDatabase` into Riverpod, then starts `TaskspaceApp`. |
| App title and routes | `lib/taskspace_app.dart` | Material app setup, system theme mode, GoRouter route table (`/`, `/my-tasks`, `/projects`, `/projects/:projectId`, `/calendar`, `/members`). |
| Desktop & compact navigation | `lib/ui/app_shell.dart` | Persistent desktop sidebar, compact app bar + bottom navigation, workspace switcher dialog, and right-side Settings drawer. |
| Colors and surfaces | `lib/ui/theme.dart` | Material 3 light/dark themes, shared surface colors, and squircle card shape. |

## Screens and interactions

| Feature | Files | Main behavior |
| --- | --- | --- |
| Home dashboard | `lib/ui/dashboard_page.dart` | Displays 2×2 totals, completion progress bar, upcoming deadlines, and recently updated tasks. |
| My Tasks & Task views | `lib/ui/task_list_page.dart` | Reusable `TaskWorkspaceView` with List, Board (Kanban drag-and-drop), and Table views, search, status/priority filters, quick complete, and duplicate/delete actions. |
| Task editor | `lib/ui/task_editor_dialog.dart` | Validates and saves task title, description, status, priority, project, assignees, and due date. |
| Projects & detail | `lib/ui/projects_page.dart`, `lib/ui/project_editor_dialog.dart`, `lib/ui/project_detail_page.dart` | Create, edit, archive, and delete projects; view project overview, progress bar, and project-scoped tasks. |
| Members | `lib/ui/members_page.dart` | Add local workspace collaborators, change member roles, and remove members. |
| Settings | `lib/ui/settings_panel.dart` | Right-side drawer for Supabase URL/key configuration, connection check, disconnect, and confirmed local-data deletion. |
| Calendar | `lib/taskspace_app.dart` → `lib/ui/placeholder_page.dart` | Route exists; Calendar view is planned for Phase 3. |

## Local data and state

| Concern | File | Main API or data |
| --- | --- | --- |
| Models & constants | `lib/data/models.dart` | `WorkspaceRecord`, `MemberRecord`, `ProjectRecord`, `TaskRecord`, `DashboardSummary`, `TaskQuery`, and status/priority/role labels. |
| SQLite setup & schema | `lib/data/local_database.dart` | `LocalDatabase.open`, `LocalDatabase.openInMemory`, version 1 tables, foreign keys, and initial workspace/user seed. |
| Workspace & member ops | `lib/data/local_database.dart` | `loadWorkspaces`, `createWorkspace`, `renameWorkspace`, `deleteWorkspace`, `loadMembers`, `addLocalMember`, `updateMemberRole`, `removeMember`. |
| Project ops | `lib/data/local_database.dart` | `loadProjects`, `loadProjectById`, `createProject`, `updateProject`, `setProjectStatus`, `deleteProject`. |
| Task & dashboard ops | `lib/data/local_database.dart` | `loadDashboardSummary`, `loadTasks`, `createTask`, `updateTask`, `updateTaskStatus`, `duplicateTask`, `deleteTask`, `clearLocalData`. |
| Riverpod providers | `lib/data/local_database.dart` | `localDatabaseProvider`, `activeWorkspaceIdProvider`, `workspacesProvider`, `currentWorkspaceProvider`, `membersProvider`, `projectsProvider`, `projectByIdProvider`, `dashboardSummaryProvider`, `taskQueryProvider`, `taskListProvider`. |

## Rust core and bindings

| Concern | File | Main behavior |
| --- | --- | --- |
| Rust crate | `rust/Cargo.toml`, `rust/src/lib.rs` | Core crate and module exports. |
| Bridge API | `rust/src/api.rs` | Functions intended for Flutter Rust Bridge generation. |
| Task/project types | `rust/src/domain.rs` | Task statuses and priorities. |
| Task rules | `rust/src/task_engine.rs` | Valid task status transitions and unit tests. |
| Validation | `rust/src/validation.rs`, `rust/src/project_engine.rs` | Task-title and project-name validation and unit tests. |
| Binding paths | `flutter_rust_bridge.yaml` | Rust input, Rust root, and generated Dart output directory. |

Generated FRB bindings have not been checked in yet. Regenerate them with `flutter_rust_bridge_codegen generate` after the code generator is installed.

## Platform identity

- User-visible name: **TasKo**.
- Android application ID: `com.example.tasko` in `android/app/build.gradle.kts`.
- Flutter package identifier and local database filename still use `taskspace` as internal names; they are not user-visible app titles.
