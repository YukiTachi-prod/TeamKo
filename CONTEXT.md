# Project: Taskspace
## A Local-First Collaborative Task Management Application

You are a senior Flutter developer, Rust engineer, software architect, and UI/UX designer.

Build a polished, cross-platform task management application inspired by Notion and Linear, designed primarily for university students working together on thesis projects.

The application is NOT a research management platform, document editor, academic reference manager, or complete university management system.

Its sole purpose is to help individuals and groups:
- Organize tasks.
- Assign responsibilities.
- Set deadlines.
- Track progress.
- Manage projects.
- Collaborate with classmates.
- Monitor workload.

Keep the application focused, lightweight, intuitive, and maintainable.

# 1. TECHNOLOGY STACK

Frontend:
- Flutter.
- Dart.
- Material 3.
- Riverpod for state management.
- GoRouter for navigation.

Core logic:
- Rust.
- Flutter Rust Bridge (FRB).
- Use Rust for business logic, validation, synchronization, and conflict handling.

Local persistence:
- SQLite.
- Versioned database migrations.
- Transactional writes.

Optional backend:
- Supabase.
- PostgreSQL.
- Supabase Auth.
- Supabase Realtime.

The application must work completely without Supabase.

# 2. CORE PRINCIPLE: LOCAL-FIRST

SQLite is the immediate source of truth for the application interface.

All task operations must work without internet access.

Implement three operating states:

### Local-only
- No account required.
- No Supabase configuration required.
- Create projects and tasks.
- Assign tasks to locally defined members.
- Manage deadlines and priorities.
- Track task progress.
- All information persists locally.

### Connected
- User configures their own Supabase Project URL and public client key.
- User authenticates.
- User can create or join collaborative workspaces.
- Workspace members can access shared projects and tasks.
- Changes synchronize between authorized users.

### Temporarily offline
- Previously synchronized data remains available.
- Users can continue creating and editing tasks.
- Changes are queued locally.
- Synchronization resumes when connectivity returns.

Never make task creation or editing dependent on network availability.

# 3. APPLICATION LAYOUT

Create a clean, Notion-inspired desktop interface.

Use three primary regions where appropriate:

### LEFT SIDEBAR
- Workspace switcher.
- Home.
- My Tasks.
- Projects.
- Calendar.
- Members.
- Favorites.
- Recently Viewed.
- Settings.

### MAIN CONTENT
- Current page title.
- Breadcrumb navigation.
- Task lists, boards, calendars, or project overview.
- Search and filtering.
- Creation controls.

### OPTIONAL RIGHT PANEL
- Selected task details.
- Task properties.
- Assignees.
- Comments.
- Activity history.

Allow the sidebar and contextual panel to collapse.

On mobile, use a responsive navigation drawer or bottom navigation.

# 4. WORKSPACE MANAGEMENT

Users can create multiple workspaces.

Examples:
- Personal Workspace.
- Thesis Group A.
- Thesis Group B.

Each workspace contains:
- Projects.
- Tasks.
- Members.
- Workspace settings.

Local workspaces must work without accounts.

Collaborative workspaces require Supabase authentication.

Support member roles:
- Owner.
- Administrator.
- Member.
- Viewer.

Enforce permissions through backend Row Level Security.

# 5. PROJECT MANAGEMENT

Projects are containers for related tasks.

Each project should support:
- Project name.
- Description.
- Icon.
- Status.
- Priority.
- Start date.
- Deadline.
- Project members.
- Task list.
- Progress indicator.

Users can create, edit, archive, and delete projects.

A project should provide an overview of its tasks and completion progress.

Do not add unnecessary project-management functionality.

# 6. TASK MANAGEMENT

This is the application's central feature.

Every task should support:

- Title.
- Description.
- Status.
- Priority.
- Assignee.
- Due date.
- Creation date.
- Last modified date.
- Related project.
- Tags.
- Subtasks.
- Comments.
- Activity history.

### Task statuses
- Backlog.
- To Do.
- In Progress.
- In Review.
- Completed.

### Priority levels
- Low.
- Normal.
- High.
- Urgent.

### Task interactions
- Create tasks.
- Edit tasks.
- Delete tasks.
- Duplicate tasks.
- Assign tasks to members.
- Change task status.
- Change priority.
- Set deadlines.
- Add subtasks.
- Add comments.
- Filter and sort tasks.
- Search tasks.
- Drag and drop tasks between board columns.

Task creation should be quick and require as few interactions as possible.

# 7. TASK VIEWS

All task views must operate on the same underlying task database.

Implement:

### Table view
Display tasks as rows with configurable columns.

### Board view
Display tasks as Kanban cards grouped by status.

### List view
Display tasks in a compact vertical arrangement.

### Calendar view
Display tasks according to their due dates.

### Timeline view
Display tasks across their scheduled dates.

Support saved views and configurable filters.

Users should be able to filter by:
- Status.
- Priority.
- Assignee.
- Project.
- Deadline.
- Tags.

# 8. PERSONAL TASK MANAGEMENT

Provide a dedicated My Tasks page.

It should automatically show tasks assigned to the currently active user.

Include useful sections:
- Today.
- Upcoming.
- Overdue.
- In Progress.
- Completed.

In local-only mode, the local user can manage their own tasks and optionally define local members for assignment and organization.

# 9. DASHBOARD

Create a useful, minimal dashboard.

Display:
- Total active tasks.
- Completed tasks.
- Overdue tasks.
- Upcoming deadlines.
- Active projects.
- Recently updated tasks.

Include a simple task completion visualization.

Avoid excessive charts and unnecessary statistics.

# 10. CALENDAR

Provide an integrated task calendar.

Users should be able to:
- View tasks by due date.
- Navigate between months.
- Navigate between weeks.
- Create tasks directly from calendar dates.
- Open tasks from calendar entries.
- Change task deadlines.

This is a task calendar, not a full personal scheduling application.

# 11. COLLABORATION

When Supabase is configured, enable:

- Workspace invitations.
- Member management.
- Shared projects.
- Task assignments.
- Comments.
- Mentions.
- Activity history.
- Notifications.
- Realtime task updates.

Every task should track who created it and who last modified it.

Use Supabase Realtime to receive updates from other workspace members.

All remote changes must also be persisted in SQLite.

# 12. SUPABASE CONFIGURATION

Create a Settings > Cloud & Synchronization section.

Allow users to enter:
- Supabase Project URL.
- Supabase public client key.

Provide:
- Test Connection.
- Connect.
- Disconnect.
- Synchronize Now.
- Connection status.
- Last successful synchronization.
- Pending changes count.

Users must deploy the application's documented Supabase SQL migrations to their own Supabase projects.

Never hardcode backend credentials.

Never request or store a service-role key in the client.

Use Supabase Auth and PostgreSQL Row Level Security.

Store sensitive session credentials using secure platform storage.

Disconnecting Supabase must never delete local data.

# 13. SYNCHRONIZATION

Implement a reliable local-first synchronization engine.

Use:
- Stable UUIDs.
- SQLite transactions.
- An outbox queue.
- Synchronization metadata.
- Version tracking.
- Soft deletion and tombstones.
- Retry mechanisms.
- Idempotent operations.

Handle simultaneous edits safely.

Use field-aware merging when possible.

For conflicting changes to the same field, provide a deterministic resolution strategy and preserve enough information to recover conflicting changes.

Do not implement complex collaborative document editing or CRDT infrastructure. This application manages tasks, not collaborative documents.

# 14. USER INTERFACE

Design the application to feel like a combination of Notion and Linear.

Visual requirements:
- Minimalist design.
- Neutral colors.
- Clean typography.
- Subtle borders.
- Consistent spacing.
- Rounded cards.
- Clear status indicators.
- Light mode.
- Dark mode.
- System theme.

Desktop:
- Persistent sidebar.
- Spacious content area.
- Keyboard shortcuts.
- Context menus.
- Drag-and-drop task management.

Mobile:
- Responsive layouts.
- Touch-friendly interactions.
- Quick task creation.
- Compact task cards.
- Mobile-friendly navigation.

# 15. DATABASE STRUCTURE

Create an appropriately normalized SQLite schema and matching PostgreSQL schema.

Essential entities:

- users
- workspaces
- workspace_members
- projects
- tasks
- task_assignees
- task_subtasks or parent_task relationships
- task_comments
- task_tags
- task_tag_assignments
- activity_logs
- notifications
- sync_outbox
- sync_metadata

Use UUID identifiers.

Include timestamps and version information where appropriate.

Support database migrations.

Avoid creating unnecessary entities for features outside the application's scope.

# 16. RUST RESPONSIBILITIES

Create modular Rust components:

- domain
- task_engine
- project_engine
- validation
- sync_engine
- conflict_resolution
- serialization

Rust handles:
- Task business rules.
- Project business rules.
- Data validation.
- Synchronization planning.
- Conflict detection.
- Data transformations.

Flutter handles:
- Rendering.
- Navigation.
- Widgets.
- Interaction.
- Presentation state.

Use Flutter Rust Bridge for communication.

Do not force every trivial UI operation through Rust.

# 17. DEVELOPMENT PHASES

Implement incrementally.

### Phase 1: Foundation
- Flutter project.
- Rust workspace.
- Flutter Rust Bridge.
- SQLite.
- Architecture.
- Design system.

### Phase 2: Core task manager
- Local workspaces.
- Projects.
- Tasks.
- Task properties.
- Task views.
- Dashboard.
- Local persistence.

### Phase 3: Productivity features
- Search.
- Filtering.
- Sorting.
- Calendar.
- Subtasks.
- Comments.
- Activity history.

### Phase 4: Supabase
- Configuration interface.
- Authentication.
- SQL migrations.
- Workspace membership.
- Permissions.

### Phase 5: Synchronization
- Outbox.
- Remote synchronization.
- Conflict handling.
- Realtime updates.
- Offline recovery.

### Phase 6: Polish
- Responsive layouts.
- Keyboard shortcuts.
- Notifications.
- Backup and export.
- Automated tests.
- Release builds.

# 18. DEVELOPMENT REQUIREMENTS

- Inspect the repository before modifying files.
- Do not overwrite existing code without understanding it.
- Keep the architecture modular.
- Maintain README.md.
- Maintain DEVELOPMENT.md.
- Maintain CHANGELOG.md.
- Write automated tests.
- Test offline persistence thoroughly.
- Never use fake implementations for core functionality.
- Never claim synchronization works without testing it.
- Do not require Supabase credentials during development.
- Keep the application functional after every development phase.

# FINAL OBJECTIVE

Deliver a lightweight, polished, local-first collaborative task manager.

A student should be able to open the application, create a workspace, create projects, organize tasks, assign responsibilities, set deadlines, and monitor progress without an account or internet connection.

When collaboration is needed, users should be able to configure their own Supabase backend and share workspaces with classmates.

The application is a task manager. Keep its scope disciplined.

Do not implement:
- Research paper writing.
- Document editors.
- Reference management.
- Citation management.
- Academic databases.
- Thesis chapter authoring.
- File-based research repositories.
- Complex knowledge management systems.

Build the task manager exceptionally well rather than building an entire productivity ecosystem.

Begin by inspecting the repository, proposing the architecture, and implementing Phase 1. Continue incrementally with working, tested features.
