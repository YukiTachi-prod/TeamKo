import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

import 'models.dart';

export 'models.dart';

final localDatabaseProvider = Provider<LocalDatabase>((ref) {
  throw StateError('LocalDatabase must be initialized before runApp.');
});

class ActiveWorkspaceNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? workspaceId) => state = workspaceId;
}

final activeWorkspaceIdProvider =
    NotifierProvider<ActiveWorkspaceNotifier, String?>(
      ActiveWorkspaceNotifier.new,
    );

final workspacesProvider = FutureProvider<List<WorkspaceRecord>>((ref) {
  return ref.watch(localDatabaseProvider).loadWorkspaces();
});

final currentWorkspaceProvider = FutureProvider<WorkspaceRecord>((ref) async {
  final workspaces = await ref.watch(workspacesProvider.future);
  final selectedId = ref.watch(activeWorkspaceIdProvider);
  if (selectedId != null) {
    for (final workspace in workspaces) {
      if (workspace.id == selectedId) return workspace;
    }
  }
  return workspaces.first;
});

final membersProvider = FutureProvider<List<MemberRecord>>((ref) async {
  final workspace = await ref.watch(currentWorkspaceProvider.future);
  return ref.watch(localDatabaseProvider).loadMembers(workspace.id);
});

final projectsProvider = FutureProvider.family<List<ProjectRecord>, bool>((
  ref,
  includeArchived,
) async {
  final workspace = await ref.watch(currentWorkspaceProvider.future);
  return ref
      .watch(localDatabaseProvider)
      .loadProjects(workspace.id, includeArchived: includeArchived);
});

final projectByIdProvider = FutureProvider.family<ProjectRecord?, String>((
  ref,
  projectId,
) async {
  final workspace = await ref.watch(currentWorkspaceProvider.future);
  return ref
      .watch(localDatabaseProvider)
      .loadProjectById(workspace.id, projectId);
});

final dashboardSummaryProvider = FutureProvider<DashboardSummary>((ref) async {
  final workspace = await ref.watch(currentWorkspaceProvider.future);
  return ref.watch(localDatabaseProvider).loadDashboardSummary(workspace.id);
});

final taskQueryProvider = FutureProvider.family<List<TaskRecord>, TaskQuery>((
  ref,
  query,
) async {
  final workspace = await ref.watch(currentWorkspaceProvider.future);
  return ref
      .watch(localDatabaseProvider)
      .loadTasks(
        workspaceId: workspace.id,
        assignedToMe: query.assignedToMe,
        projectId: query.projectId,
      );
});

final taskListProvider = FutureProvider.family<List<TaskRecord>, bool>((
  ref,
  assignedToMe,
) {
  return ref.watch(taskQueryProvider(TaskQuery(assignedToMe: assignedToMe)).future);
});

void invalidateWorkspaceData(WidgetRef ref) {
  ref.invalidate(workspacesProvider);
  ref.invalidate(currentWorkspaceProvider);
  ref.invalidate(membersProvider);
  ref.invalidate(projectsProvider);
  ref.invalidate(projectByIdProvider);
  ref.invalidate(dashboardSummaryProvider);
  ref.invalidate(taskQueryProvider);
  ref.invalidate(taskListProvider);
}

class LocalDatabase {
  LocalDatabase._(this._database);

  final sqflite.Database _database;
  static const _uuid = Uuid();
  static const _schemaVersion = 1;

  static Future<LocalDatabase> open() async {
    if (!kIsWeb && (Platform.isLinux || Platform.isWindows)) {
      sqfliteFfiInit();
      sqflite.databaseFactory = databaseFactoryFfi;
    }

    final supportDirectory = await getApplicationSupportDirectory();
    final databasePath = p.join(supportDirectory.path, 'taskspace.sqlite');
    final database = await sqflite.openDatabase(
      databasePath,
      version: _schemaVersion,
      onConfigure: (db) async => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: _createSchema,
      onUpgrade: _upgradeSchema,
    );
    return LocalDatabase._(database);
  }

  @visibleForTesting
  static Future<LocalDatabase> openInMemory() async {
    sqfliteFfiInit();
    final database = await databaseFactoryFfi.openDatabase(
      sqflite.inMemoryDatabasePath,
      options: sqflite.OpenDatabaseOptions(
        version: _schemaVersion,
        onConfigure: (db) async => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: _createSchema,
        onUpgrade: _upgradeSchema,
      ),
    );
    return LocalDatabase._(database);
  }

  Future<void> close() => _database.close();

  static Future<void> _createSchema(sqflite.Database db, int version) async {
    await db.execute('''
        CREATE TABLE users (
          id TEXT PRIMARY KEY,
          display_name TEXT NOT NULL,
          created_at TEXT NOT NULL
        )
      ''');
    await db.execute('''
        CREATE TABLE workspaces (
          id TEXT PRIMARY KEY,
          name TEXT NOT NULL,
          kind TEXT NOT NULL DEFAULT 'local' CHECK (kind IN ('local', 'shared')),
          created_at TEXT NOT NULL,
          updated_at TEXT NOT NULL,
          version INTEGER NOT NULL DEFAULT 1,
          deleted_at TEXT
        )
      ''');
    await db.execute('''
        CREATE TABLE workspace_members (
          workspace_id TEXT NOT NULL REFERENCES workspaces(id) ON DELETE CASCADE,
          user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
          role TEXT NOT NULL CHECK (role IN ('owner', 'administrator', 'member', 'viewer')),
          joined_at TEXT NOT NULL,
          PRIMARY KEY (workspace_id, user_id)
        )
      ''');
    await db.execute('''
        CREATE TABLE projects (
          id TEXT PRIMARY KEY,
          workspace_id TEXT NOT NULL REFERENCES workspaces(id),
          name TEXT NOT NULL,
          description TEXT NOT NULL DEFAULT '',
          icon TEXT,
          status TEXT NOT NULL DEFAULT 'active',
          priority TEXT NOT NULL DEFAULT 'normal',
          starts_at TEXT,
          due_at TEXT,
          created_at TEXT NOT NULL,
          updated_at TEXT NOT NULL,
          version INTEGER NOT NULL DEFAULT 1,
          deleted_at TEXT
        )
      ''');
    await db.execute('''
        CREATE TABLE tasks (
          id TEXT PRIMARY KEY,
          workspace_id TEXT NOT NULL REFERENCES workspaces(id),
          project_id TEXT REFERENCES projects(id),
          parent_task_id TEXT REFERENCES tasks(id),
          title TEXT NOT NULL,
          description TEXT NOT NULL DEFAULT '',
          status TEXT NOT NULL DEFAULT 'backlog'
            CHECK (status IN ('backlog', 'todo', 'in_progress', 'in_review', 'completed')),
          priority TEXT NOT NULL DEFAULT 'normal'
            CHECK (priority IN ('low', 'normal', 'high', 'urgent')),
          due_at TEXT,
          created_by TEXT REFERENCES users(id),
          modified_by TEXT REFERENCES users(id),
          created_at TEXT NOT NULL,
          updated_at TEXT NOT NULL,
          version INTEGER NOT NULL DEFAULT 1,
          deleted_at TEXT
        )
      ''');
    await db.execute('''
        CREATE TABLE task_assignees (
          task_id TEXT NOT NULL REFERENCES tasks(id) ON DELETE CASCADE,
          user_id TEXT NOT NULL REFERENCES users(id),
          assigned_at TEXT NOT NULL,
          PRIMARY KEY (task_id, user_id)
        )
      ''');
    await db.execute('''
      CREATE TABLE task_comments (
        id TEXT PRIMARY KEY,
        task_id TEXT NOT NULL REFERENCES tasks(id) ON DELETE CASCADE,
        author_id TEXT NOT NULL REFERENCES users(id),
        body TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        version INTEGER NOT NULL DEFAULT 1,
        deleted_at TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE task_tags (
        id TEXT PRIMARY KEY,
        workspace_id TEXT NOT NULL REFERENCES workspaces(id),
        name TEXT NOT NULL,
        color TEXT,
        UNIQUE (workspace_id, name)
      )
    ''');
    await db.execute('''
      CREATE TABLE task_tag_assignments (
        task_id TEXT NOT NULL REFERENCES tasks(id) ON DELETE CASCADE,
        tag_id TEXT NOT NULL REFERENCES task_tags(id) ON DELETE CASCADE,
        PRIMARY KEY (task_id, tag_id)
      )
    ''');
    await db.execute('''
      CREATE TABLE activity_logs (
        id TEXT PRIMARY KEY,
        workspace_id TEXT NOT NULL REFERENCES workspaces(id),
        task_id TEXT REFERENCES tasks(id) ON DELETE SET NULL,
        actor_id TEXT REFERENCES users(id),
        action TEXT NOT NULL,
        details_json TEXT NOT NULL DEFAULT '{}',
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE notifications (
        id TEXT PRIMARY KEY,
        workspace_id TEXT NOT NULL REFERENCES workspaces(id),
        user_id TEXT NOT NULL REFERENCES users(id),
        task_id TEXT REFERENCES tasks(id) ON DELETE SET NULL,
        kind TEXT NOT NULL,
        payload_json TEXT NOT NULL DEFAULT '{}',
        created_at TEXT NOT NULL,
        read_at TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE sync_outbox (
        id TEXT PRIMARY KEY,
        workspace_id TEXT NOT NULL REFERENCES workspaces(id),
        entity_type TEXT NOT NULL,
        entity_id TEXT NOT NULL,
        operation TEXT NOT NULL,
        payload_json TEXT NOT NULL,
        created_at TEXT NOT NULL,
        attempts INTEGER NOT NULL DEFAULT 0,
        last_error TEXT,
        next_attempt_at TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE sync_metadata (
        workspace_id TEXT PRIMARY KEY REFERENCES workspaces(id),
        remote_cursor TEXT,
        last_synced_at TEXT,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX tasks_workspace_status ON tasks(workspace_id, status)',
    );
    await db.execute('CREATE INDEX tasks_due_at ON tasks(due_at)');
    await db.execute(
      'CREATE INDEX projects_workspace ON projects(workspace_id, deleted_at)',
    );
    await db.execute(
      'CREATE INDEX task_comments_task ON task_comments(task_id, created_at)',
    );
    await db.execute(
      'CREATE INDEX sync_outbox_pending ON sync_outbox(next_attempt_at, created_at)',
    );

    await _seedInitialWorkspace(db);
  }

  static Future<void> _seedInitialWorkspace(sqflite.DatabaseExecutor db) async {
    final now = DateTime.now().toUtc().toIso8601String();
    final userId = _uuid.v4();
    final workspaceId = _uuid.v4();
    await db.insert('users', {
      'id': userId,
      'display_name': 'You',
      'created_at': now,
    });
    await db.insert('workspaces', {
      'id': workspaceId,
      'name': 'Personal Workspace',
      'created_at': now,
      'updated_at': now,
    });
    await db.insert('workspace_members', {
      'workspace_id': workspaceId,
      'user_id': userId,
      'role': 'owner',
      'joined_at': now,
    });
  }

  static Future<void> _upgradeSchema(
    sqflite.Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 1 && newVersion >= 1) {
      await _createSchema(db, newVersion);
    }
  }

  Future<String> _resolveWorkspaceId([String? workspaceId]) async {
    if (workspaceId != null) {
      final rows = await _database.query(
        'workspaces',
        columns: ['id'],
        where: 'id = ? AND deleted_at IS NULL',
        whereArgs: [workspaceId],
        limit: 1,
      );
      if (rows.isNotEmpty) return rows.first['id']! as String;
    }
    final rows = await _database.query(
      'workspaces',
      columns: ['id'],
      where: 'deleted_at IS NULL',
      orderBy: 'created_at ASC',
      limit: 1,
    );
    return rows.first['id']! as String;
  }

  Future<String> _primaryUserId(String workspaceId) async {
    final member = await _database.query(
      'workspace_members',
      columns: ['user_id'],
      where: 'workspace_id = ?',
      whereArgs: [workspaceId],
      orderBy: "CASE role WHEN 'owner' THEN 0 ELSE 1 END, joined_at ASC",
      limit: 1,
    );
    if (member.isNotEmpty) return member.first['user_id']! as String;
    final user = await _database.query(
      'users',
      columns: ['id'],
      orderBy: 'created_at ASC',
      limit: 1,
    );
    return user.first['id']! as String;
  }

  // ---------------------------------------------------------------------------
  // Workspaces
  // ---------------------------------------------------------------------------

  Future<List<WorkspaceRecord>> loadWorkspaces() async {
    final rows = await _database.query(
      'workspaces',
      where: 'deleted_at IS NULL',
      orderBy: 'created_at ASC',
    );
    return rows.map(WorkspaceRecord.fromMap).toList(growable: false);
  }

  Future<WorkspaceRecord> createWorkspace(String name) async {
    final normalized = name.trim();
    if (normalized.isEmpty) {
      throw ArgumentError('A workspace name is required.');
    }
    if (normalized.runes.length > 100) {
      throw ArgumentError('Workspace names can contain up to 100 characters.');
    }

    final now = DateTime.now().toUtc().toIso8601String();
    final workspaceId = _uuid.v4();
    final existingUsers = await _database.query(
      'users',
      columns: ['id'],
      orderBy: 'created_at ASC',
      limit: 1,
    );
    final ownerId = existingUsers.first['id']! as String;

    await _database.transaction((txn) async {
      await txn.insert('workspaces', {
        'id': workspaceId,
        'name': normalized,
        'kind': 'local',
        'created_at': now,
        'updated_at': now,
      });
      await txn.insert('workspace_members', {
        'workspace_id': workspaceId,
        'user_id': ownerId,
        'role': 'owner',
        'joined_at': now,
      });
    });

    final rows = await _database.query(
      'workspaces',
      where: 'id = ?',
      whereArgs: [workspaceId],
      limit: 1,
    );
    return WorkspaceRecord.fromMap(rows.single);
  }

  Future<void> renameWorkspace(String workspaceId, String name) async {
    final normalized = name.trim();
    if (normalized.isEmpty || normalized.runes.length > 100) {
      throw ArgumentError('Enter a workspace name up to 100 characters.');
    }
    final existing = await _database.query(
      'workspaces',
      columns: ['version'],
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [workspaceId],
      limit: 1,
    );
    if (existing.isEmpty) return;
    await _database.update(
      'workspaces',
      {
        'name': normalized,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
        'version': (existing.single['version']! as int) + 1,
      },
      where: 'id = ?',
      whereArgs: [workspaceId],
    );
  }

  Future<void> deleteWorkspace(String workspaceId) async {
    final active = await loadWorkspaces();
    if (active.length <= 1) {
      throw StateError('At least one workspace must remain.');
    }
    final existing = await _database.query(
      'workspaces',
      columns: ['version'],
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [workspaceId],
      limit: 1,
    );
    if (existing.isEmpty) return;
    final now = DateTime.now().toUtc().toIso8601String();
    await _database.update(
      'workspaces',
      {
        'deleted_at': now,
        'updated_at': now,
        'version': (existing.single['version']! as int) + 1,
      },
      where: 'id = ?',
      whereArgs: [workspaceId],
    );
  }

  // ---------------------------------------------------------------------------
  // Members
  // ---------------------------------------------------------------------------

  Future<List<MemberRecord>> loadMembers([String? workspaceId]) async {
    final resolvedId = await _resolveWorkspaceId(workspaceId);
    final rows = await _database.rawQuery(
      '''
      SELECT
        wm.workspace_id,
        wm.user_id,
        wm.role,
        wm.joined_at,
        u.display_name
      FROM workspace_members wm
      INNER JOIN users u ON u.id = wm.user_id
      WHERE wm.workspace_id = ?
      ORDER BY CASE wm.role
        WHEN 'owner' THEN 0
        WHEN 'administrator' THEN 1
        WHEN 'member' THEN 2
        ELSE 3
      END, wm.joined_at ASC
      ''',
      [resolvedId],
    );
    return rows.map(MemberRecord.fromMap).toList(growable: false);
  }

  Future<MemberRecord> addLocalMember({
    required String workspaceId,
    required String displayName,
    String role = 'member',
  }) async {
    final normalized = displayName.trim();
    if (normalized.isEmpty) {
      throw ArgumentError('A member name is required.');
    }
    if (normalized.runes.length > 80) {
      throw ArgumentError('Member names can contain up to 80 characters.');
    }
    if (!kMemberRoles.contains(role)) {
      throw ArgumentError('Choose a valid member role.');
    }

    final now = DateTime.now().toUtc().toIso8601String();
    final userId = _uuid.v4();
    await _database.transaction((txn) async {
      await txn.insert('users', {
        'id': userId,
        'display_name': normalized,
        'created_at': now,
      });
      await txn.insert('workspace_members', {
        'workspace_id': workspaceId,
        'user_id': userId,
        'role': role,
        'joined_at': now,
      });
    });

    return MemberRecord(
      userId: userId,
      workspaceId: workspaceId,
      displayName: normalized,
      role: role,
      joinedAt: DateTime.parse(now).toLocal(),
    );
  }

  Future<void> updateMemberRole({
    required String workspaceId,
    required String userId,
    required String role,
  }) async {
    if (!kMemberRoles.contains(role)) {
      throw ArgumentError('Choose a valid member role.');
    }
    await _database.update(
      'workspace_members',
      {'role': role},
      where: 'workspace_id = ? AND user_id = ?',
      whereArgs: [workspaceId, userId],
    );
  }

  Future<void> removeMember({
    required String workspaceId,
    required String userId,
  }) async {
    final members = await loadMembers(workspaceId);
    final target = members.where((m) => m.userId == userId).firstOrNull;
    if (target == null) return;
    if (target.role == 'owner') {
      final ownerCount = members.where((m) => m.role == 'owner').length;
      if (ownerCount <= 1) {
        throw StateError('A workspace must keep at least one owner.');
      }
    }
    await _database.transaction((txn) async {
      await txn.rawDelete(
        '''
        DELETE FROM task_assignees
        WHERE user_id = ?
          AND task_id IN (SELECT id FROM tasks WHERE workspace_id = ?)
        ''',
        [userId, workspaceId],
      );
      await txn.delete(
        'workspace_members',
        where: 'workspace_id = ? AND user_id = ?',
        whereArgs: [workspaceId, userId],
      );
    });
  }

  // ---------------------------------------------------------------------------
  // Projects
  // ---------------------------------------------------------------------------

  Future<List<ProjectRecord>> loadProjects(
    String workspaceId, {
    bool includeArchived = false,
  }) async {
    final rows = await _database.rawQuery(
      '''
      SELECT
        p.*,
        COUNT(CASE WHEN t.id IS NOT NULL AND t.deleted_at IS NULL THEN 1 END) AS total_tasks,
        COUNT(CASE WHEN t.id IS NOT NULL AND t.deleted_at IS NULL AND t.status = 'completed' THEN 1 END) AS completed_tasks
      FROM projects p
      LEFT JOIN tasks t ON t.project_id = p.id
      WHERE p.workspace_id = ?
        AND p.deleted_at IS NULL
        ${includeArchived ? '' : "AND p.status != 'archived'"}
      GROUP BY p.id
      ORDER BY CASE p.status
        WHEN 'active' THEN 0
        WHEN 'paused' THEN 1
        WHEN 'completed' THEN 2
        ELSE 3
      END, p.due_at IS NULL, p.due_at, p.updated_at DESC
      ''',
      [workspaceId],
    );
    return rows.map(ProjectRecord.fromMap).toList(growable: false);
  }

  Future<ProjectRecord?> loadProjectById(
    String workspaceId,
    String projectId,
  ) async {
    final rows = await _database.rawQuery(
      '''
      SELECT
        p.*,
        COUNT(CASE WHEN t.id IS NOT NULL AND t.deleted_at IS NULL THEN 1 END) AS total_tasks,
        COUNT(CASE WHEN t.id IS NOT NULL AND t.deleted_at IS NULL AND t.status = 'completed' THEN 1 END) AS completed_tasks
      FROM projects p
      LEFT JOIN tasks t ON t.project_id = p.id
      WHERE p.workspace_id = ?
        AND p.id = ?
        AND p.deleted_at IS NULL
      GROUP BY p.id
      LIMIT 1
      ''',
      [workspaceId, projectId],
    );
    if (rows.isEmpty) return null;
    return ProjectRecord.fromMap(rows.single);
  }

  Future<String> createProject({
    required String workspaceId,
    required String name,
    String description = '',
    String? icon,
    String status = 'active',
    String priority = 'normal',
    DateTime? startsAt,
    DateTime? dueAt,
  }) async {
    final normalized = name.trim();
    if (normalized.isEmpty) {
      throw ArgumentError('A project name is required.');
    }
    if (normalized.runes.length > 120) {
      throw ArgumentError('Project names can contain up to 120 characters.');
    }
    if (!kProjectStatuses.contains(status) || !kPriorities.contains(priority)) {
      throw ArgumentError('Choose a valid project status and priority.');
    }
    final now = DateTime.now().toUtc().toIso8601String();
    final projectId = _uuid.v4();
    await _database.insert('projects', {
      'id': projectId,
      'workspace_id': workspaceId,
      'name': normalized,
      'description': description.trim(),
      'icon': icon,
      'status': status,
      'priority': priority,
      'starts_at': startsAt?.toUtc().toIso8601String(),
      'due_at': dueAt?.toUtc().toIso8601String(),
      'created_at': now,
      'updated_at': now,
    });
    return projectId;
  }

  Future<void> updateProject({
    required String id,
    required String name,
    required String description,
    String? icon,
    required String status,
    required String priority,
    DateTime? startsAt,
    DateTime? dueAt,
  }) async {
    final normalized = name.trim();
    if (normalized.isEmpty || normalized.runes.length > 120) {
      throw ArgumentError('Enter a project name with up to 120 characters.');
    }
    if (!kProjectStatuses.contains(status) || !kPriorities.contains(priority)) {
      throw ArgumentError('Choose a valid project status and priority.');
    }
    final existing = await _database.query(
      'projects',
      columns: ['version'],
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
      limit: 1,
    );
    if (existing.isEmpty) return;
    await _database.update(
      'projects',
      {
        'name': normalized,
        'description': description.trim(),
        'icon': icon,
        'status': status,
        'priority': priority,
        'starts_at': startsAt?.toUtc().toIso8601String(),
        'due_at': dueAt?.toUtc().toIso8601String(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
        'version': (existing.single['version']! as int) + 1,
      },
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
    );
  }

  Future<void> setProjectStatus(String id, String status) async {
    if (!kProjectStatuses.contains(status)) {
      throw ArgumentError('Choose a valid project status.');
    }
    final existing = await _database.query(
      'projects',
      columns: ['version'],
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
      limit: 1,
    );
    if (existing.isEmpty) return;
    await _database.update(
      'projects',
      {
        'status': status,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
        'version': (existing.single['version']! as int) + 1,
      },
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
    );
  }

  Future<void> deleteProject(String id) async {
    final existing = await _database.query(
      'projects',
      columns: ['version'],
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
      limit: 1,
    );
    if (existing.isEmpty) return;
    final now = DateTime.now().toUtc().toIso8601String();
    await _database.transaction((txn) async {
      await txn.update(
        'tasks',
        {'project_id': null, 'updated_at': now},
        where: 'project_id = ? AND deleted_at IS NULL',
        whereArgs: [id],
      );
      await txn.update(
        'projects',
        {
          'deleted_at': now,
          'updated_at': now,
          'version': (existing.single['version']! as int) + 1,
        },
        where: 'id = ? AND deleted_at IS NULL',
        whereArgs: [id],
      );
    });
  }

  // ---------------------------------------------------------------------------
  // Dashboard
  // ---------------------------------------------------------------------------

  Future<DashboardSummary> loadDashboardSummary([String? workspaceId]) async {
    final resolvedId = await _resolveWorkspaceId(workspaceId);
    final workspaces = await _database.query(
      'workspaces',
      columns: ['id', 'name'],
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [resolvedId],
      limit: 1,
    );
    final workspace = workspaces.first;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final taskRows = await _database.rawQuery(
      '''
      SELECT
        COUNT(CASE WHEN status != 'completed' THEN 1 END) AS active,
        COUNT(CASE WHEN status = 'completed' THEN 1 END) AS completed,
        COUNT(CASE WHEN status != 'completed' AND due_at < ? THEN 1 END) AS overdue
      FROM tasks
      WHERE workspace_id = ? AND deleted_at IS NULL
    ''',
      [nowIso, resolvedId],
    );
    final projectRows = await _database.rawQuery(
      '''
      SELECT COUNT(*) AS total FROM projects
      WHERE workspace_id = ? AND deleted_at IS NULL AND status = 'active'
    ''',
      [resolvedId],
    );

    final upcomingRows = await _database.rawQuery(
      '''
      SELECT t.*, p.name AS project_name
      FROM tasks t
      LEFT JOIN projects p ON p.id = t.project_id AND p.deleted_at IS NULL
      WHERE t.workspace_id = ?
        AND t.deleted_at IS NULL
        AND t.status != 'completed'
        AND t.due_at IS NOT NULL
      ORDER BY t.due_at ASC
      LIMIT 5
      ''',
      [resolvedId],
    );

    final recentRows = await _database.rawQuery(
      '''
      SELECT t.*, p.name AS project_name
      FROM tasks t
      LEFT JOIN projects p ON p.id = t.project_id AND p.deleted_at IS NULL
      WHERE t.workspace_id = ?
        AND t.deleted_at IS NULL
      ORDER BY t.updated_at DESC
      LIMIT 5
      ''',
      [resolvedId],
    );

    final upcoming = await _hydrateTasks(upcomingRows);
    final recent = await _hydrateTasks(recentRows);

    return DashboardSummary(
      workspaceId: resolvedId,
      workspaceName: workspace['name']! as String,
      activeTasks: taskRows.single['active']! as int,
      completedTasks: taskRows.single['completed']! as int,
      overdueTasks: taskRows.single['overdue']! as int,
      activeProjects: projectRows.single['total']! as int,
      upcomingTasks: upcoming,
      recentlyUpdatedTasks: recent,
    );
  }

  // ---------------------------------------------------------------------------
  // Tasks
  // ---------------------------------------------------------------------------

  Future<List<TaskRecord>> loadTasks({
    String? workspaceId,
    required bool assignedToMe,
    String? projectId,
  }) async {
    final resolvedId = await _resolveWorkspaceId(workspaceId);
    final primaryUser = assignedToMe ? await _primaryUserId(resolvedId) : null;

    final whereClauses = <String>[
      't.workspace_id = ?',
      't.deleted_at IS NULL',
    ];
    final args = <Object?>[resolvedId];

    if (projectId != null) {
      whereClauses.add('t.project_id = ?');
      args.add(projectId);
    }

    var joinAssignee = '';
    if (assignedToMe && primaryUser != null) {
      joinAssignee =
          'INNER JOIN task_assignees ta ON ta.task_id = t.id AND ta.user_id = ?';
      args.insert(0, primaryUser);
    }

    final rows = await _database.rawQuery(
      '''
      SELECT t.*, p.name AS project_name
      FROM tasks t
      $joinAssignee
      LEFT JOIN projects p ON p.id = t.project_id AND p.deleted_at IS NULL
      WHERE ${whereClauses.join(' AND ')}
      ORDER BY CASE t.status
        WHEN 'in_progress' THEN 0
        WHEN 'todo' THEN 1
        WHEN 'in_review' THEN 2
        WHEN 'backlog' THEN 3
        ELSE 4
      END, t.due_at IS NULL, t.due_at, t.updated_at DESC
      ''',
      args,
    );
    return _hydrateTasks(rows);
  }

  Future<List<TaskRecord>> _hydrateTasks(
    List<Map<String, Object?>> rows,
  ) async {
    if (rows.isEmpty) return const [];
    final taskIds = rows.map((r) => r['id']! as String).toList(growable: false);
    final placeholders = List.filled(taskIds.length, '?').join(', ');
    final assigneeRows = await _database.rawQuery(
      '''
      SELECT ta.task_id, ta.user_id, u.display_name
      FROM task_assignees ta
      INNER JOIN users u ON u.id = ta.user_id
      WHERE ta.task_id IN ($placeholders)
      ORDER BY ta.assigned_at ASC
      ''',
      taskIds,
    );

    final idsByTask = <String, List<String>>{};
    final namesByTask = <String, List<String>>{};
    for (final row in assigneeRows) {
      final taskId = row['task_id']! as String;
      idsByTask.putIfAbsent(taskId, () => []).add(row['user_id']! as String);
      namesByTask
          .putIfAbsent(taskId, () => [])
          .add(row['display_name']! as String);
    }

    return rows
        .map(
          (row) => TaskRecord.fromMap(
            row,
            assigneeIds: List.unmodifiable(idsByTask[row['id']] ?? const []),
            assigneeNames: List.unmodifiable(
              namesByTask[row['id']] ?? const [],
            ),
          ),
        )
        .toList(growable: false);
  }

  Future<String> createTask({
    String? workspaceId,
    String? projectId,
    required String title,
    required String description,
    required String priority,
    required String status,
    DateTime? dueAt,
    List<String>? assigneeIds,
  }) async {
    final normalizedTitle = title.trim();
    if (normalizedTitle.isEmpty) {
      throw ArgumentError('A task title is required.');
    }
    if (normalizedTitle.runes.length > 200) {
      throw ArgumentError('Task titles can contain up to 200 characters.');
    }
    if (!kTaskStatuses.contains(status) || !kPriorities.contains(priority)) {
      throw ArgumentError('Choose a valid task status and priority.');
    }

    final resolvedWorkspaceId = await _resolveWorkspaceId(workspaceId);
    final userId = await _primaryUserId(resolvedWorkspaceId);
    final resolvedAssignees = assigneeIds ?? [userId];
    final now = DateTime.now().toUtc().toIso8601String();
    final taskId = _uuid.v4();

    await _database.transaction((txn) async {
      await txn.insert('tasks', {
        'id': taskId,
        'workspace_id': resolvedWorkspaceId,
        'project_id': projectId,
        'title': normalizedTitle,
        'description': description.trim(),
        'status': status,
        'priority': priority,
        'due_at': dueAt?.toUtc().toIso8601String(),
        'created_by': userId,
        'modified_by': userId,
        'created_at': now,
        'updated_at': now,
      });
      for (final assigneeId in resolvedAssignees.toSet()) {
        await txn.insert('task_assignees', {
          'task_id': taskId,
          'user_id': assigneeId,
          'assigned_at': now,
        });
      }
    });
    return taskId;
  }

  Future<void> updateTask({
    required String id,
    String? projectId,
    bool updateProject = false,
    required String title,
    required String description,
    required String priority,
    required String status,
    DateTime? dueAt,
    List<String>? assigneeIds,
  }) async {
    final normalizedTitle = title.trim();
    if (normalizedTitle.isEmpty || normalizedTitle.runes.length > 200) {
      throw ArgumentError('Enter a task title with up to 200 characters.');
    }
    if (!kTaskStatuses.contains(status) || !kPriorities.contains(priority)) {
      throw ArgumentError('Choose a valid task status and priority.');
    }
    final task = await _database.query(
      'tasks',
      columns: ['workspace_id', 'version'],
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
      limit: 1,
    );
    if (task.isEmpty) return;
    final workspaceId = task.single['workspace_id']! as String;
    final userId = await _primaryUserId(workspaceId);
    final now = DateTime.now().toUtc().toIso8601String();

    await _database.transaction((txn) async {
      final values = <String, Object?>{
        'title': normalizedTitle,
        'description': description.trim(),
        'priority': priority,
        'status': status,
        'due_at': dueAt?.toUtc().toIso8601String(),
        'modified_by': userId,
        'updated_at': now,
        'version': (task.single['version']! as int) + 1,
      };
      if (updateProject) {
        values['project_id'] = projectId;
      }
      await txn.update(
        'tasks',
        values,
        where: 'id = ? AND deleted_at IS NULL',
        whereArgs: [id],
      );
      if (assigneeIds != null) {
        await txn.delete(
          'task_assignees',
          where: 'task_id = ?',
          whereArgs: [id],
        );
        for (final assigneeId in assigneeIds.toSet()) {
          await txn.insert('task_assignees', {
            'task_id': id,
            'user_id': assigneeId,
            'assigned_at': now,
          });
        }
      }
    });
  }

  Future<void> updateTaskStatus(String id, String status) async {
    if (!kTaskStatuses.contains(status)) {
      throw ArgumentError('Choose a valid task status.');
    }
    final task = await _database.query(
      'tasks',
      columns: ['workspace_id', 'version'],
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
      limit: 1,
    );
    if (task.isEmpty) return;
    final workspaceId = task.single['workspace_id']! as String;
    final userId = await _primaryUserId(workspaceId);
    await _database.update(
      'tasks',
      {
        'status': status,
        'modified_by': userId,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
        'version': (task.single['version']! as int) + 1,
      },
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
    );
  }

  Future<String?> duplicateTask(String id) async {
    final rows = await _database.query(
      'tasks',
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final source = rows.single;
    final assignees = await _database.query(
      'task_assignees',
      columns: ['user_id'],
      where: 'task_id = ?',
      whereArgs: [id],
    );
    final originalTitle = source['title']! as String;
    final copyTitle = originalTitle.runes.length > 190
        ? '${originalTitle.substring(0, 190)} (copy)'
        : '$originalTitle (copy)';
    return createTask(
      workspaceId: source['workspace_id']! as String,
      projectId: source['project_id'] as String?,
      title: copyTitle,
      description: source['description']! as String,
      priority: source['priority']! as String,
      status: source['status']! as String,
      dueAt: source['due_at'] == null
          ? null
          : DateTime.parse(source['due_at']! as String).toLocal(),
      assigneeIds: assignees.map((a) => a['user_id']! as String).toList(),
    );
  }

  Future<void> deleteTask(String id) async {
    final now = DateTime.now().toUtc().toIso8601String();
    final task = await _database.query(
      'tasks',
      columns: ['version'],
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
      limit: 1,
    );
    if (task.isEmpty) return;
    await _database.update(
      'tasks',
      {
        'deleted_at': now,
        'updated_at': now,
        'version': (task.single['version']! as int) + 1,
      },
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
    );
  }

  Future<void> clearLocalData() async {
    await _database.transaction((txn) async {
      for (final table in [
        'task_tag_assignments',
        'task_comments',
        'task_assignees',
        'notifications',
        'activity_logs',
        'sync_outbox',
        'sync_metadata',
        'tasks',
        'projects',
        'task_tags',
        'workspace_members',
        'workspaces',
        'users',
      ]) {
        await txn.delete(table);
      }
      await _seedInitialWorkspace(txn);
    });
  }
}
