# TeamKo Function Map

This document maps user-facing behavior to the files that own it, so contributors can find the right entry point without searching the whole repository.

## App startup and navigation

| Concern | Entry point | What it owns |
| --- | --- | --- |
| Startup | `lib/main.dart` | Initializes Flutter, opens SQLite, injects `LocalDatabase` into Riverpod, then starts `TaskspaceApp`. |
| App title and routes | `lib/taskspace_app.dart` | Material app setup, system theme mode, GoRouter route table (`/`, `/my-tasks`, `/projects`, `/projects/:projectId`, `/calendar`, `/members`). |
| Desktop & compact navigation | `lib/ui/app_shell.dart` | Persistent desktop sidebar, compact app bar with left-aligned workspace chooser + bottom navigation, local/online workspace switcher & creator dialogs, and right-side Settings drawer. |
| Colors and surfaces | `lib/ui/theme.dart`, `lib/ui/flat_components.dart` | Light/dark `TaskspacePalette` tokens, customizable theme mode & accent (`appearanceProvider`), typography scale, and shared `FlatCard`, `FlatPill`, `FlatIconBadge`, and `FlatSectionHeader` widgets. |

## Screens and interactions

| Feature | Files | Main behavior |
| --- | --- | --- |
| Home dashboard | `lib/ui/dashboard_page.dart` | Displays 2×2 totals, completion progress bar, upcoming deadlines, and recently updated tasks. |
| My Tasks & Task views | `lib/ui/task_list_page.dart` | Reusable `TaskWorkspaceView` with List, Board (Kanban drag-and-drop), and Table views, search, sorting, extended filters (status, priority, deadline, assignee, project, tags), saved views, and quick actions. |
| Task detail panel | `lib/ui/task_detail_panel.dart` | Responsive slide-over panel / sheet for task properties, tags, subtasks, comments, and activity history. |
| Task editor | `lib/ui/task_editor_dialog.dart` | Validates and saves task title, description, status, priority, project, assignees, tags, and due date. |
| Projects & detail | `lib/ui/projects_page.dart`, `lib/ui/project_editor_dialog.dart`, `lib/ui/project_detail_page.dart` | Create, edit, archive, and delete projects; view project overview, progress bar, and project-scoped tasks. |
| Members | `lib/ui/members_page.dart` | Online-only collaborator management: add members by validated UUID, copy member UUIDs, change roles, and remove members (adding members is hidden for local workspaces). |
| Settings | `lib/ui/settings_panel.dart` | Right-side drawer for Supabase URL/key configuration, connection check, disconnect, and confirmed local-data deletion. |
| Calendar | `lib/ui/calendar_page.dart` | Month/Week task calendar with date navigation, selected-day agenda, quick creation on any date, and drag-and-drop or picker rescheduling. |

## Local data and state

| Concern | File | Main API or data |
| --- | --- | --- |
| Models & constants | `lib/data/models.dart` | `WorkspaceRecord`, `MemberRecord`, `ProjectRecord`, `TaskRecord`, `TagRecord`, `TaskCommentRecord`, `ActivityLogRecord`, `SavedViewRecord`, `DashboardSummary`, `TaskQuery`, and label/sort helpers. |
| SQLite setup & schema | `lib/data/local_database.dart` | `LocalDatabase.open`, `LocalDatabase.openInMemory`, version 2 schema (with `saved_views` migration), foreign keys, and initial workspace/user seed. |
| Workspace & member ops | `lib/data/local_database.dart` | `loadWorkspaces`, `createWorkspace` (`local` or `shared`), `renameWorkspace`, `deleteWorkspace`, `loadMembers`, `addMemberByUuid` (online workspaces only), `updateMemberRole`, `removeMember`. |
| Project ops | `lib/data/local_database.dart` | `loadProjects`, `loadProjectById`, `createProject`, `updateProject`, `setProjectStatus`, `deleteProject`. |
| Task, subtask, tag, comment & view ops | `lib/data/local_database.dart` | `loadDashboardSummary`, `loadTasks`, `loadTaskById`, `createTask`, `updateTask`, `updateTaskStatus`, `updateTaskPriority`, `updateTaskDueDate`, `duplicateTask`, `deleteTask`, `loadSubtasks`, `createSubtask`, `toggleSubtask`, `deleteSubtask`, `loadTags`, `createTag`, `toggleTaskTag`, `loadTaskComments`, `addTaskComment`, `deleteTaskComment`, `loadTaskActivity`, `loadSavedViews`, `createSavedView`, `deleteSavedView`, `clearLocalData`. |
| Riverpod providers | `lib/data/local_database.dart` | `localDatabaseProvider`, `activeWorkspaceIdProvider`, `workspacesProvider`, `currentWorkspaceProvider`, `membersProvider`, `projectsProvider`, `projectByIdProvider`, `dashboardSummaryProvider`, `taskQueryProvider`, `taskListProvider`, `tagsProvider`, `savedViewsProvider`, `taskByIdProvider`, `subtasksProvider`, `taskCommentsProvider`, `taskActivityProvider`. |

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

## Supabase backend

| Concern | File | Main behavior |
| --- | --- | --- |
| PostgreSQL schema & RLS | `supabase/schema.sql` | Idempotent SQL script creating all 12 tables, indexes, `auth.users` profile sync trigger, and workspace role-based Row Level Security policies. |

## Platform identity

- User-visible name: **TeamKo**.
- Dart/Flutter package name: `teamko` in `pubspec.yaml`.
- Android application ID / iOS & macOS bundle ID / Linux application ID: `com.example.teamko`.
- Local SQLite database filename still uses `taskspace.sqlite` to preserve existing local data.
