import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:uuid/uuid.dart';

import 'database_runtime.dart' as database_runtime;
import 'models.dart';
import 'supabase_config.dart';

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

final currentWorkspaceRoleProvider = FutureProvider<String>((ref) async {
  final workspace = await ref.watch(currentWorkspaceProvider.future);
  if (!workspace.isOnline) return 'owner';
  final config = await ref.watch(supabaseConfigProvider.future);
  final userId = config.userUuid;
  if (userId == null) return 'owner';
  final members = await ref.watch(membersProvider.future);
  for (final member in members) {
    if (member.userId == userId) return member.role;
  }
  return 'viewer';
});

bool canToggleTaskCompletion(String role) =>
    role == 'owner' || role == 'administrator' || role == 'member';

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
  return ref.watch(
    taskQueryProvider(TaskQuery(assignedToMe: assignedToMe)).future,
  );
});

final tagsProvider = FutureProvider<List<TagRecord>>((ref) async {
  final workspace = await ref.watch(currentWorkspaceProvider.future);
  return ref.watch(localDatabaseProvider).loadTags(workspace.id);
});

final savedViewsProvider = FutureProvider<List<SavedViewRecord>>((ref) async {
  final workspace = await ref.watch(currentWorkspaceProvider.future);
  return ref.watch(localDatabaseProvider).loadSavedViews(workspace.id);
});

final taskByIdProvider = FutureProvider.family<TaskRecord?, String>((
  ref,
  taskId,
) {
  return ref.watch(localDatabaseProvider).loadTaskById(taskId);
});

final subtasksProvider = FutureProvider.family<List<TaskRecord>, String>((
  ref,
  parentTaskId,
) {
  return ref.watch(localDatabaseProvider).loadSubtasks(parentTaskId);
});

final taskCommentsProvider =
    FutureProvider.family<List<TaskCommentRecord>, String>((ref, taskId) {
      return ref.watch(localDatabaseProvider).loadTaskComments(taskId);
    });

final taskActivityProvider =
    FutureProvider.family<List<ActivityLogRecord>, String>((ref, taskId) {
      return ref.watch(localDatabaseProvider).loadTaskActivity(taskId);
    });

final notificationsProvider = FutureProvider<List<NotificationRecord>>((ref) {
  return ref.watch(localDatabaseProvider).loadNotifications();
});

void invalidateWorkspaceData(WidgetRef ref) {
  ref.invalidate(workspacesProvider);
  ref.invalidate(currentWorkspaceProvider);
  ref.invalidate(membersProvider);
  ref.invalidate(currentWorkspaceRoleProvider);
  ref.invalidate(projectsProvider);
  ref.invalidate(projectByIdProvider);
  ref.invalidate(dashboardSummaryProvider);
  ref.invalidate(taskQueryProvider);
  ref.invalidate(taskListProvider);
  ref.invalidate(tagsProvider);
  ref.invalidate(savedViewsProvider);
  ref.invalidate(taskByIdProvider);
  ref.invalidate(subtasksProvider);
  ref.invalidate(taskCommentsProvider);
  ref.invalidate(taskActivityProvider);
  ref.invalidate(notificationsProvider);
}

class LocalDatabase {
  LocalDatabase._(this._database);

  final sqflite.Database _database;
  static const _uuid = Uuid();
  static const _schemaVersion = 2;

  /// Optional listener invoked after local project/task/tag/comment writes so
  /// online workspaces can push changes to Supabase immediately.
  void Function()? onLocalDataChanged;

  /// Currently authenticated Supabase user ID, if signed in. Used so online
  /// workspace queries (like My Tasks) and `modified_by` / activity attribution
  /// reflect the signed-in user (e.g. administrator or member) rather than
  /// always defaulting to the workspace owner.
  String? activeUserId;

  void _notifyLocalDataChanged() {
    onLocalDataChanged?.call();
  }

  static Future<LocalDatabase> open() async {
    if (kIsWeb) {
      database_runtime.prepareDatabaseRuntime();
    } else if (defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.windows) {
      database_runtime.prepareDatabaseRuntime();
    }

    final databasePath = kIsWeb
        ? 'teamko.sqlite'
        : p.join(
            (await getApplicationSupportDirectory()).path,
            'taskspace.sqlite',
          );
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
    database_runtime.prepareDatabaseRuntime();
    final database = await database_runtime.openInMemoryDatabase(
      sqflite.OpenDatabaseOptions(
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

    await _createV2Schema(db);
    await _seedInitialWorkspace(db);
  }

  static Future<void> _createV2Schema(sqflite.Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS saved_views (
        id TEXT PRIMARY KEY,
        workspace_id TEXT NOT NULL REFERENCES workspaces(id) ON DELETE CASCADE,
        name TEXT NOT NULL,
        view_mode TEXT NOT NULL DEFAULT 'list',
        filter_json TEXT NOT NULL DEFAULT '{}',
        sort_by TEXT NOT NULL DEFAULT 'default',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS tasks_parent ON tasks(parent_task_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS activity_logs_task ON activity_logs(task_id, created_at)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS saved_views_workspace ON saved_views(workspace_id)',
    );
  }

  static const _localUserId = 'local-user';

  static Future<void> _seedInitialWorkspace(sqflite.DatabaseExecutor db) async {
    final now = DateTime.now().toUtc().toIso8601String();
    final workspaceId = _uuid.v4();
    await db.insert('users', {
      'id': _localUserId,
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
      'user_id': _localUserId,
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
      return;
    }
    if (oldVersion < 2 && newVersion >= 2) {
      await _createV2Schema(db);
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
    final currentUid = activeUserId?.trim();
    if (currentUid != null && currentUid.isNotEmpty) {
      final selfMember = await _database.query(
        'workspace_members',
        columns: ['user_id'],
        where: 'workspace_id = ? AND user_id = ?',
        whereArgs: [workspaceId, currentUid],
        limit: 1,
      );
      if (selfMember.isNotEmpty) {
        return selfMember.first['user_id']! as String;
      }
    }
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

  Future<WorkspaceRecord> createWorkspace(
    String name, {
    String kind = 'local',
    String? ownerUserId,
    String? ownerDisplayName,
  }) async {
    final normalized = name.trim();
    if (normalized.isEmpty) {
      throw ArgumentError('A workspace name is required.');
    }
    if (normalized.runes.length > 100) {
      throw ArgumentError('Workspace names can contain up to 100 characters.');
    }
    if (kind != 'local' && kind != 'shared') {
      throw ArgumentError('Choose a valid workspace type.');
    }

    final now = DateTime.now().toUtc().toIso8601String();
    final workspaceId = _uuid.v4();
    final requestedOwner = ownerUserId?.trim().toLowerCase();
    final useRequestedOwner =
        requestedOwner != null &&
        Uuid.isValidUUID(fromString: requestedOwner);
    final resolvedOwnerName = (ownerDisplayName ?? '').trim().isNotEmpty
        ? ownerDisplayName!.trim()
        : 'You';
    late final String ownerId;
    if (useRequestedOwner) {
      ownerId = requestedOwner;
    } else {
      final existingUsers = await _database.query(
        'users',
        columns: ['id'],
        orderBy: 'created_at ASC',
        limit: 1,
      );
      ownerId = existingUsers.first['id']! as String;
    }

    await _database.transaction((txn) async {
      if (useRequestedOwner) {
        final existing = await txn.query(
          'users',
          columns: ['id'],
          where: 'id = ?',
          whereArgs: [ownerId],
          limit: 1,
        );
        if (existing.isEmpty) {
          await txn.insert('users', {
            'id': ownerId,
            'display_name': resolvedOwnerName,
            'created_at': now,
          });
        } else if ((ownerDisplayName ?? '').trim().isNotEmpty) {
          await txn.update(
            'users',
            {'display_name': resolvedOwnerName},
            where: 'id = ?',
            whereArgs: [ownerId],
          );
        }
      }
      await txn.insert('workspaces', {
        'id': workspaceId,
        'name': normalized,
        'kind': kind,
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

  Future<MemberRecord> addMemberByUuid({
    required String workspaceId,
    required String userId,
    String? displayName,
    String role = 'member',
  }) async {
    final workspaceRows = await _database.query(
      'workspaces',
      columns: ['kind'],
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [workspaceId],
      limit: 1,
    );
    if (workspaceRows.isEmpty) {
      throw StateError('Workspace not found.');
    }
    if (workspaceRows.single['kind'] != 'shared') {
      throw StateError('Members can only be added to online workspaces.');
    }

    final normalizedUuid = userId.trim().toLowerCase();
    if (!Uuid.isValidUUID(fromString: normalizedUuid)) {
      throw ArgumentError('Enter a valid member UUID.');
    }

    final normalizedName = (displayName ?? '').trim();
    if (normalizedName.runes.length > 80) {
      throw ArgumentError('Member names can contain up to 80 characters.');
    }
    if (!kMemberRoles.contains(role)) {
      throw ArgumentError('Choose a valid member role.');
    }

    final existingMember = await _database.query(
      'workspace_members',
      columns: ['user_id'],
      where: 'workspace_id = ? AND user_id = ?',
      whereArgs: [workspaceId, normalizedUuid],
      limit: 1,
    );
    if (existingMember.isNotEmpty) {
      throw StateError('This member is already in the workspace.');
    }

    final now = DateTime.now().toUtc().toIso8601String();
    late final String resolvedName;
    await _database.transaction((txn) async {
      final existingUser = await txn.query(
        'users',
        columns: ['display_name'],
        where: 'id = ?',
        whereArgs: [normalizedUuid],
        limit: 1,
      );
      if (existingUser.isNotEmpty) {
        final currentName = existingUser.single['display_name']! as String;
        resolvedName = normalizedName.isNotEmpty ? normalizedName : currentName;
        if (normalizedName.isNotEmpty && normalizedName != currentName) {
          await txn.update(
            'users',
            {'display_name': normalizedName},
            where: 'id = ?',
            whereArgs: [normalizedUuid],
          );
        }
      } else {
        resolvedName = normalizedName.isNotEmpty
            ? normalizedName
            : 'Member ${normalizedUuid.substring(0, 8)}';
        await txn.insert('users', {
          'id': normalizedUuid,
          'display_name': resolvedName,
          'created_at': now,
        });
      }
      await txn.insert('workspace_members', {
        'workspace_id': workspaceId,
        'user_id': normalizedUuid,
        'role': role,
        'joined_at': now,
      });
    });

    return MemberRecord(
      userId: normalizedUuid,
      workspaceId: workspaceId,
      displayName: resolvedName,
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
        COUNT(CASE WHEN t.id IS NOT NULL AND t.deleted_at IS NULL AND t.parent_task_id IS NULL THEN 1 END) AS total_tasks,
        COUNT(CASE WHEN t.id IS NOT NULL AND t.deleted_at IS NULL AND t.parent_task_id IS NULL AND t.status = 'completed' THEN 1 END) AS completed_tasks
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
        COUNT(CASE WHEN t.id IS NOT NULL AND t.deleted_at IS NULL AND t.parent_task_id IS NULL THEN 1 END) AS total_tasks,
        COUNT(CASE WHEN t.id IS NOT NULL AND t.deleted_at IS NULL AND t.parent_task_id IS NULL AND t.status = 'completed' THEN 1 END) AS completed_tasks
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
    _notifyLocalDataChanged();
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
    _notifyLocalDataChanged();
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
    _notifyLocalDataChanged();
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
    _notifyLocalDataChanged();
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
      WHERE workspace_id = ? AND deleted_at IS NULL AND parent_task_id IS NULL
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
        AND t.parent_task_id IS NULL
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
        AND t.parent_task_id IS NULL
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
      't.parent_task_id IS NULL',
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

    final rows = await _database.rawQuery('''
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
      ''', args);
    return _hydrateTasks(rows);
  }

  Future<TaskRecord?> loadTaskById(String taskId) async {
    final rows = await _database.rawQuery(
      '''
      SELECT t.*, p.name AS project_name
      FROM tasks t
      LEFT JOIN projects p ON p.id = t.project_id AND p.deleted_at IS NULL
      WHERE t.id = ? AND t.deleted_at IS NULL
      LIMIT 1
      ''',
      [taskId],
    );
    if (rows.isEmpty) return null;
    return (await _hydrateTasks(rows)).single;
  }

  Future<List<TaskRecord>> _hydrateTasks(
    List<Map<String, Object?>> rows,
  ) async {
    if (rows.isEmpty) return const [];
    final taskIds = rows.map((r) => r['id']! as String).toList(growable: false);
    final placeholders = List.filled(taskIds.length, '?').join(', ');

    final assigneeRows = await _database.rawQuery('''
      SELECT ta.task_id, ta.user_id, u.display_name
      FROM task_assignees ta
      INNER JOIN users u ON u.id = ta.user_id
      WHERE ta.task_id IN ($placeholders)
      ORDER BY ta.assigned_at ASC
      ''', taskIds);

    final idsByTask = <String, List<String>>{};
    final namesByTask = <String, List<String>>{};
    for (final row in assigneeRows) {
      final taskId = row['task_id']! as String;
      idsByTask.putIfAbsent(taskId, () => []).add(row['user_id']! as String);
      namesByTask
          .putIfAbsent(taskId, () => [])
          .add(row['display_name']! as String);
    }

    final tagRows = await _database.rawQuery('''
      SELECT tta.task_id, tt.id, tt.workspace_id, tt.name, tt.color
      FROM task_tag_assignments tta
      INNER JOIN task_tags tt ON tt.id = tta.tag_id
      WHERE tta.task_id IN ($placeholders)
      ORDER BY tt.name ASC
      ''', taskIds);

    final tagsByTask = <String, List<TagRecord>>{};
    for (final row in tagRows) {
      final taskId = row['task_id']! as String;
      tagsByTask.putIfAbsent(taskId, () => []).add(TagRecord.fromMap(row));
    }

    final subtaskRows = await _database.rawQuery('''
      SELECT
        parent_task_id,
        COUNT(*) AS total,
        COUNT(CASE WHEN status = 'completed' THEN 1 END) AS completed
      FROM tasks
      WHERE parent_task_id IN ($placeholders) AND deleted_at IS NULL
      GROUP BY parent_task_id
      ''', taskIds);

    final subtaskTotalByTask = <String, int>{};
    final subtaskCompletedByTask = <String, int>{};
    for (final row in subtaskRows) {
      final parentId = row['parent_task_id']! as String;
      subtaskTotalByTask[parentId] = (row['total'] as int?) ?? 0;
      subtaskCompletedByTask[parentId] = (row['completed'] as int?) ?? 0;
    }

    final commentRows = await _database.rawQuery('''
      SELECT task_id, COUNT(*) AS total
      FROM task_comments
      WHERE task_id IN ($placeholders) AND deleted_at IS NULL
      GROUP BY task_id
      ''', taskIds);

    final commentsByTask = <String, int>{};
    for (final row in commentRows) {
      commentsByTask[row['task_id']! as String] = (row['total'] as int?) ?? 0;
    }

    return rows
        .map((row) {
          final id = row['id']! as String;
          return TaskRecord.fromMap(
            row,
            assigneeIds: List.unmodifiable(idsByTask[id] ?? const []),
            assigneeNames: List.unmodifiable(namesByTask[id] ?? const []),
            tags: List.unmodifiable(tagsByTask[id] ?? const []),
            subtaskTotal: subtaskTotalByTask[id] ?? 0,
            subtaskCompleted: subtaskCompletedByTask[id] ?? 0,
            commentCount: commentsByTask[id] ?? 0,
          );
        })
        .toList(growable: false);
  }

  Future<void> _recordActivity(
    sqflite.DatabaseExecutor db, {
    required String workspaceId,
    required String? taskId,
    required String? actorId,
    required String action,
    Map<String, Object?> details = const {},
    String? createdAtIso,
  }) async {
    await db.insert('activity_logs', {
      'id': _uuid.v4(),
      'workspace_id': workspaceId,
      'task_id': taskId,
      'actor_id': actorId,
      'action': action,
      'details_json': jsonEncode(details),
      'created_at': createdAtIso ?? DateTime.now().toUtc().toIso8601String(),
    });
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
    List<String>? tagIds,
    String activityAction = 'created',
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
      if (tagIds != null) {
        for (final tagId in tagIds.toSet()) {
          await txn.insert('task_tag_assignments', {
            'task_id': taskId,
            'tag_id': tagId,
          });
        }
      }
      await _recordActivity(
        txn,
        workspaceId: resolvedWorkspaceId,
        taskId: taskId,
        actorId: userId,
        action: activityAction,
        createdAtIso: now,
      );
    });
    _notifyLocalDataChanged();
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
    List<String>? tagIds,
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
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
      limit: 1,
    );
    if (task.isEmpty) return;
    final current = task.single;
    final workspaceId = current['workspace_id']! as String;
    final userId = await _primaryUserId(workspaceId);
    final now = DateTime.now().toUtc().toIso8601String();
    final nextDueIso = dueAt?.toUtc().toIso8601String();

    final changedFields = <String>[];
    if (current['title'] != normalizedTitle) changedFields.add('title');
    if (current['description'] != description.trim()) {
      changedFields.add('description');
    }
    if (current['status'] != status) changedFields.add('status');
    if (current['priority'] != priority) changedFields.add('priority');
    if (current['due_at'] != nextDueIso) changedFields.add('due date');
    if (updateProject && current['project_id'] != projectId) {
      changedFields.add('project');
    }
    if (assigneeIds != null) changedFields.add('assignees');
    if (tagIds != null) changedFields.add('tags');

    await _database.transaction((txn) async {
      final values = <String, Object?>{
        'title': normalizedTitle,
        'description': description.trim(),
        'priority': priority,
        'status': status,
        'due_at': nextDueIso,
        'modified_by': userId,
        'updated_at': now,
        'version': (current['version']! as int) + 1,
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
      if (tagIds != null) {
        await txn.delete(
          'task_tag_assignments',
          where: 'task_id = ?',
          whereArgs: [id],
        );
        for (final tagId in tagIds.toSet()) {
          await txn.insert('task_tag_assignments', {
            'task_id': id,
            'tag_id': tagId,
          });
        }
      }
      if (changedFields.isNotEmpty) {
        await _recordActivity(
          txn,
          workspaceId: workspaceId,
          taskId: id,
          actorId: userId,
          action: 'updated',
          details: {'fields': changedFields},
          createdAtIso: now,
        );
      }
    });
    _notifyLocalDataChanged();
  }

  Future<void> updateTaskStatus(String id, String status) async {
    if (!kTaskStatuses.contains(status)) {
      throw ArgumentError('Choose a valid task status.');
    }
    final task = await _database.query(
      'tasks',
      columns: ['workspace_id', 'status', 'version'],
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
      limit: 1,
    );
    if (task.isEmpty) return;
    final previousStatus = task.single['status']! as String;
    if (previousStatus == status) return;
    final workspaceId = task.single['workspace_id']! as String;
    final userId = await _primaryUserId(workspaceId);
    final now = DateTime.now().toUtc().toIso8601String();
    await _database.transaction((txn) async {
      await txn.update(
        'tasks',
        {
          'status': status,
          'modified_by': userId,
          'updated_at': now,
          'version': (task.single['version']! as int) + 1,
        },
        where: 'id = ? AND deleted_at IS NULL',
        whereArgs: [id],
      );
      await _recordActivity(
        txn,
        workspaceId: workspaceId,
        taskId: id,
        actorId: userId,
        action: 'status_changed',
        details: {'from': previousStatus, 'to': status},
        createdAtIso: now,
      );
    });
    _notifyLocalDataChanged();
  }

  Future<void> updateTaskPriority(String id, String priority) async {
    if (!kPriorities.contains(priority)) {
      throw ArgumentError('Choose a valid task priority.');
    }
    final task = await _database.query(
      'tasks',
      columns: ['workspace_id', 'priority', 'version'],
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
      limit: 1,
    );
    if (task.isEmpty) return;
    if (task.single['priority'] == priority) return;
    final workspaceId = task.single['workspace_id']! as String;
    final userId = await _primaryUserId(workspaceId);
    final now = DateTime.now().toUtc().toIso8601String();
    await _database.transaction((txn) async {
      await txn.update(
        'tasks',
        {
          'priority': priority,
          'modified_by': userId,
          'updated_at': now,
          'version': (task.single['version']! as int) + 1,
        },
        where: 'id = ? AND deleted_at IS NULL',
        whereArgs: [id],
      );
      await _recordActivity(
        txn,
        workspaceId: workspaceId,
        taskId: id,
        actorId: userId,
        action: 'updated',
        details: {
          'fields': ['priority'],
        },
        createdAtIso: now,
      );
    });
    _notifyLocalDataChanged();
  }

  Future<void> updateTaskDueDate(String id, DateTime? dueAt) async {
    final task = await _database.query(
      'tasks',
      columns: ['workspace_id', 'due_at', 'version'],
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
      limit: 1,
    );
    if (task.isEmpty) return;
    final nextDueIso = dueAt?.toUtc().toIso8601String();
    if (task.single['due_at'] == nextDueIso) return;
    final workspaceId = task.single['workspace_id']! as String;
    final userId = await _primaryUserId(workspaceId);
    final now = DateTime.now().toUtc().toIso8601String();
    await _database.transaction((txn) async {
      await txn.update(
        'tasks',
        {
          'due_at': nextDueIso,
          'modified_by': userId,
          'updated_at': now,
          'version': (task.single['version']! as int) + 1,
        },
        where: 'id = ? AND deleted_at IS NULL',
        whereArgs: [id],
      );
      await _recordActivity(
        txn,
        workspaceId: workspaceId,
        taskId: id,
        actorId: userId,
        action: 'due_date_changed',
        details: {'to': nextDueIso},
        createdAtIso: now,
      );
    });
    _notifyLocalDataChanged();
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
    final tags = await _database.query(
      'task_tag_assignments',
      columns: ['tag_id'],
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
      tagIds: tags.map((t) => t['tag_id']! as String).toList(),
      activityAction: 'duplicated',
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
    await _database.transaction((txn) async {
      await txn.update(
        'tasks',
        {
          'deleted_at': now,
          'updated_at': now,
          'version': (task.single['version']! as int) + 1,
        },
        where: 'id = ? AND deleted_at IS NULL',
        whereArgs: [id],
      );
      await txn.update(
        'tasks',
        {'deleted_at': now, 'updated_at': now},
        where: 'parent_task_id = ? AND deleted_at IS NULL',
        whereArgs: [id],
      );
    });
    _notifyLocalDataChanged();
  }

  // ---------------------------------------------------------------------------
  // Subtasks
  // ---------------------------------------------------------------------------

  Future<List<TaskRecord>> loadSubtasks(String parentTaskId) async {
    final rows = await _database.rawQuery(
      '''
      SELECT t.*, NULL AS project_name
      FROM tasks t
      WHERE t.parent_task_id = ? AND t.deleted_at IS NULL
      ORDER BY CASE WHEN t.status = 'completed' THEN 1 ELSE 0 END, t.created_at ASC
      ''',
      [parentTaskId],
    );
    return rows.map((row) => TaskRecord.fromMap(row)).toList(growable: false);
  }

  Future<String> createSubtask({
    required String parentTaskId,
    required String title,
  }) async {
    final normalized = title.trim();
    if (normalized.isEmpty) {
      throw ArgumentError('A subtask title is required.');
    }
    if (normalized.runes.length > 200) {
      throw ArgumentError('Subtask titles can contain up to 200 characters.');
    }
    final parentRows = await _database.query(
      'tasks',
      columns: ['workspace_id', 'project_id'],
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [parentTaskId],
      limit: 1,
    );
    if (parentRows.isEmpty) {
      throw StateError('Parent task not found.');
    }
    final workspaceId = parentRows.single['workspace_id']! as String;
    final projectId = parentRows.single['project_id'] as String?;
    final userId = await _primaryUserId(workspaceId);
    final now = DateTime.now().toUtc().toIso8601String();
    final subtaskId = _uuid.v4();

    await _database.transaction((txn) async {
      await txn.insert('tasks', {
        'id': subtaskId,
        'workspace_id': workspaceId,
        'project_id': projectId,
        'parent_task_id': parentTaskId,
        'title': normalized,
        'description': '',
        'status': 'todo',
        'priority': 'normal',
        'created_by': userId,
        'modified_by': userId,
        'created_at': now,
        'updated_at': now,
      });
      await _recordActivity(
        txn,
        workspaceId: workspaceId,
        taskId: parentTaskId,
        actorId: userId,
        action: 'subtask_added',
        details: {'title': normalized},
        createdAtIso: now,
      );
    });
    _notifyLocalDataChanged();
    return subtaskId;
  }

  Future<void> toggleSubtask(String subtaskId) async {
    final rows = await _database.query(
      'tasks',
      columns: ['workspace_id', 'parent_task_id', 'title', 'status', 'version'],
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [subtaskId],
      limit: 1,
    );
    if (rows.isEmpty) return;
    final row = rows.single;
    final workspaceId = row['workspace_id']! as String;
    final parentId = row['parent_task_id'] as String?;
    final nextStatus = row['status'] == 'completed' ? 'todo' : 'completed';
    final userId = await _primaryUserId(workspaceId);
    final now = DateTime.now().toUtc().toIso8601String();

    await _database.transaction((txn) async {
      await txn.update(
        'tasks',
        {
          'status': nextStatus,
          'modified_by': userId,
          'updated_at': now,
          'version': (row['version']! as int) + 1,
        },
        where: 'id = ?',
        whereArgs: [subtaskId],
      );
      if (parentId != null) {
        await _recordActivity(
          txn,
          workspaceId: workspaceId,
          taskId: parentId,
          actorId: userId,
          action: nextStatus == 'completed'
              ? 'subtask_completed'
              : 'subtask_reopened',
          details: {'title': row['title']! as String},
          createdAtIso: now,
        );
      }
    });
    _notifyLocalDataChanged();
  }

  Future<void> deleteSubtask(String subtaskId) async {
    final rows = await _database.query(
      'tasks',
      columns: ['workspace_id', 'parent_task_id', 'title', 'version'],
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [subtaskId],
      limit: 1,
    );
    if (rows.isEmpty) return;
    final row = rows.single;
    final workspaceId = row['workspace_id']! as String;
    final parentId = row['parent_task_id'] as String?;
    final userId = await _primaryUserId(workspaceId);
    final now = DateTime.now().toUtc().toIso8601String();

    await _database.transaction((txn) async {
      await txn.update(
        'tasks',
        {
          'deleted_at': now,
          'updated_at': now,
          'version': (row['version']! as int) + 1,
        },
        where: 'id = ?',
        whereArgs: [subtaskId],
      );
      if (parentId != null) {
        await _recordActivity(
          txn,
          workspaceId: workspaceId,
          taskId: parentId,
          actorId: userId,
          action: 'subtask_deleted',
          details: {'title': row['title']! as String},
          createdAtIso: now,
        );
      }
    });
    _notifyLocalDataChanged();
  }

  // ---------------------------------------------------------------------------
  // Tags
  // ---------------------------------------------------------------------------

  Future<List<TagRecord>> loadTags([String? workspaceId]) async {
    final resolvedId = await _resolveWorkspaceId(workspaceId);
    final rows = await _database.query(
      'task_tags',
      where: 'workspace_id = ?',
      whereArgs: [resolvedId],
      orderBy: 'name ASC',
    );
    return rows.map(TagRecord.fromMap).toList(growable: false);
  }

  Future<TagRecord> createTag({
    required String workspaceId,
    required String name,
    String? color,
  }) async {
    final normalized = name.trim();
    if (normalized.isEmpty) {
      throw ArgumentError('A tag name is required.');
    }
    if (normalized.runes.length > 40) {
      throw ArgumentError('Tag names can contain up to 40 characters.');
    }
    final existing = await _database.query(
      'task_tags',
      where: 'workspace_id = ? AND LOWER(name) = LOWER(?)',
      whereArgs: [workspaceId, normalized],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      return TagRecord.fromMap(existing.single);
    }
    final id = _uuid.v4();
    await _database.insert('task_tags', {
      'id': id,
      'workspace_id': workspaceId,
      'name': normalized,
      'color': color ?? kTagColorHexes.first,
    });
    _notifyLocalDataChanged();
    return TagRecord(
      id: id,
      workspaceId: workspaceId,
      name: normalized,
      color: color ?? kTagColorHexes.first,
    );
  }

  Future<void> deleteTag(String tagId) async {
    await _database.delete('task_tags', where: 'id = ?', whereArgs: [tagId]);
    _notifyLocalDataChanged();
  }

  Future<void> toggleTaskTag({
    required String taskId,
    required TagRecord tag,
    required bool assign,
  }) async {
    final taskRows = await _database.query(
      'tasks',
      columns: ['workspace_id'],
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [taskId],
      limit: 1,
    );
    if (taskRows.isEmpty) return;
    final workspaceId = taskRows.single['workspace_id']! as String;
    final userId = await _primaryUserId(workspaceId);
    final now = DateTime.now().toUtc().toIso8601String();

    await _database.transaction((txn) async {
      if (assign) {
        await txn.insert(
          'task_tag_assignments',
          {'task_id': taskId, 'tag_id': tag.id},
          conflictAlgorithm: sqflite.ConflictAlgorithm.ignore,
        );
      } else {
        await txn.delete(
          'task_tag_assignments',
          where: 'task_id = ? AND tag_id = ?',
          whereArgs: [taskId, tag.id],
        );
      }
      await _recordActivity(
        txn,
        workspaceId: workspaceId,
        taskId: taskId,
        actorId: userId,
        action: assign ? 'tag_added' : 'tag_removed',
        details: {'tag': tag.name},
        createdAtIso: now,
      );
    });
    _notifyLocalDataChanged();
  }

  // ---------------------------------------------------------------------------
  // Comments
  // ---------------------------------------------------------------------------

  Future<List<TaskCommentRecord>> loadTaskComments(String taskId) async {
    final rows = await _database.rawQuery(
      '''
      SELECT c.*, u.display_name AS author_name
      FROM task_comments c
      LEFT JOIN users u ON u.id = c.author_id
      WHERE c.task_id = ? AND c.deleted_at IS NULL
      ORDER BY c.created_at ASC
      ''',
      [taskId],
    );
    return rows.map(TaskCommentRecord.fromMap).toList(growable: false);
  }

  Future<TaskCommentRecord> addTaskComment({
    required String taskId,
    required String body,
  }) async {
    final normalized = body.trim();
    if (normalized.isEmpty) {
      throw ArgumentError('A comment cannot be empty.');
    }
    if (normalized.runes.length > 2000) {
      throw ArgumentError('Comments can contain up to 2000 characters.');
    }
    final taskRows = await _database.query(
      'tasks',
      columns: ['workspace_id'],
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [taskId],
      limit: 1,
    );
    if (taskRows.isEmpty) {
      throw StateError('Task not found.');
    }
    final workspaceId = taskRows.single['workspace_id']! as String;
    final userId = await _primaryUserId(workspaceId);
    final userRows = await _database.query(
      'users',
      columns: ['display_name'],
      where: 'id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    final authorName = userRows.isNotEmpty
        ? userRows.single['display_name']! as String
        : 'You';
    final now = DateTime.now().toUtc().toIso8601String();
    final commentId = _uuid.v4();

    await _database.transaction((txn) async {
      await txn.insert('task_comments', {
        'id': commentId,
        'task_id': taskId,
        'author_id': userId,
        'body': normalized,
        'created_at': now,
        'updated_at': now,
      });
      await _recordActivity(
        txn,
        workspaceId: workspaceId,
        taskId: taskId,
        actorId: userId,
        action: 'comment_added',
        createdAtIso: now,
      );
    });

    final parsedTime = DateTime.parse(now).toLocal();
    _notifyLocalDataChanged();
    return TaskCommentRecord(
      id: commentId,
      taskId: taskId,
      authorId: userId,
      authorName: authorName,
      body: normalized,
      createdAt: parsedTime,
      updatedAt: parsedTime,
    );
  }

  Future<void> deleteTaskComment(String commentId) async {
    final rows = await _database.query(
      'task_comments',
      columns: ['version'],
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [commentId],
      limit: 1,
    );
    if (rows.isEmpty) return;
    final now = DateTime.now().toUtc().toIso8601String();
    await _database.update(
      'task_comments',
      {
        'deleted_at': now,
        'updated_at': now,
        'version': (rows.single['version']! as int) + 1,
      },
      where: 'id = ?',
      whereArgs: [commentId],
    );
    _notifyLocalDataChanged();
  }

  // ---------------------------------------------------------------------------
  // Activity History
  // ---------------------------------------------------------------------------

  Future<List<ActivityLogRecord>> loadTaskActivity(String taskId) async {
    final rows = await _database.rawQuery(
      '''
      SELECT a.*, u.display_name AS actor_name
      FROM activity_logs a
      LEFT JOIN users u ON u.id = a.actor_id
      WHERE a.task_id = ?
      ORDER BY a.created_at DESC
      LIMIT 50
      ''',
      [taskId],
    );
    return rows.map(ActivityLogRecord.fromMap).toList(growable: false);
  }

  // ---------------------------------------------------------------------------
  // Saved Views
  // ---------------------------------------------------------------------------

  Future<List<SavedViewRecord>> loadSavedViews([String? workspaceId]) async {
    final resolvedId = await _resolveWorkspaceId(workspaceId);
    final rows = await _database.query(
      'saved_views',
      where: 'workspace_id = ?',
      whereArgs: [resolvedId],
      orderBy: 'created_at ASC',
    );
    return rows.map(SavedViewRecord.fromMap).toList(growable: false);
  }

  Future<SavedViewRecord> createSavedView({
    required String workspaceId,
    required String name,
    required String viewMode,
    required Map<String, Object?> filters,
    required String sortBy,
  }) async {
    final normalized = name.trim();
    if (normalized.isEmpty) {
      throw ArgumentError('A view name is required.');
    }
    if (normalized.runes.length > 80) {
      throw ArgumentError('View names can contain up to 80 characters.');
    }
    final now = DateTime.now().toUtc().toIso8601String();
    final id = _uuid.v4();
    await _database.insert('saved_views', {
      'id': id,
      'workspace_id': workspaceId,
      'name': normalized,
      'view_mode': viewMode,
      'filter_json': jsonEncode(filters),
      'sort_by': sortBy,
      'created_at': now,
      'updated_at': now,
    });
    final parsed = DateTime.parse(now).toLocal();
    return SavedViewRecord(
      id: id,
      workspaceId: workspaceId,
      name: normalized,
      viewMode: viewMode,
      filters: filters,
      sortBy: sortBy,
      createdAt: parsed,
      updatedAt: parsed,
    );
  }

  Future<void> deleteSavedView(String id) async {
    await _database.delete('saved_views', where: 'id = ?', whereArgs: [id]);
  }

  // ---------------------------------------------------------------------------
  // Remote workspace sync & notifications
  // ---------------------------------------------------------------------------

  Future<void> upsertRemoteWorkspacesAndMembers({
    required List<Map<String, Object?>> workspaces,
    required List<Map<String, Object?>> members,
  }) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await _database.transaction((txn) async {
      for (final ws in workspaces) {
        final id = (ws['id'] as String?)?.trim();
        final name = (ws['name'] as String?)?.trim();
        if (id == null || id.isEmpty || name == null || name.isEmpty) continue;
        final kind = ws['kind'] == 'local' ? 'local' : 'shared';
        final createdAt = (ws['created_at'] as String?) ?? now;
        final updatedAt = (ws['updated_at'] as String?) ?? now;
        final existing = await txn.query(
          'workspaces',
          columns: ['id'],
          where: 'id = ?',
          whereArgs: [id],
          limit: 1,
        );
        if (existing.isEmpty) {
          await txn.insert('workspaces', {
            'id': id,
            'name': name,
            'kind': kind,
            'created_at': createdAt,
            'updated_at': updatedAt,
            'deleted_at': null,
          });
        } else {
          await txn.update(
            'workspaces',
            {
              'name': name,
              'kind': kind,
              'updated_at': updatedAt,
              'deleted_at': null,
            },
            where: 'id = ?',
            whereArgs: [id],
          );
        }
      }

      for (final m in members) {
        final workspaceId = (m['workspace_id'] as String?)?.trim();
        final userId = (m['user_id'] as String?)?.trim();
        final role = (m['role'] as String?)?.trim() ?? 'member';
        if (workspaceId == null ||
            workspaceId.isEmpty ||
            userId == null ||
            userId.isEmpty ||
            !kMemberRoles.contains(role)) {
          continue;
        }
        final joinedAt = (m['joined_at'] as String?) ?? now;
        final displayName =
            ((m['display_name'] as String?)?.trim().isNotEmpty == true)
            ? (m['display_name']! as String).trim()
            : 'Member ${userId.substring(0, userId.length >= 8 ? 8 : userId.length)}';

        final existingUser = await txn.query(
          'users',
          columns: ['id'],
          where: 'id = ?',
          whereArgs: [userId],
          limit: 1,
        );
        if (existingUser.isEmpty) {
          await txn.insert('users', {
            'id': userId,
            'display_name': displayName,
            'created_at': joinedAt,
          });
        } else {
          await txn.update(
            'users',
            {'display_name': displayName},
            where: 'id = ?',
            whereArgs: [userId],
          );
        }

        final existingMember = await txn.query(
          'workspace_members',
          columns: ['user_id'],
          where: 'workspace_id = ? AND user_id = ?',
          whereArgs: [workspaceId, userId],
          limit: 1,
        );
        if (existingMember.isEmpty) {
          await txn.insert('workspace_members', {
            'workspace_id': workspaceId,
            'user_id': userId,
            'role': role,
            'joined_at': joinedAt,
          });
        } else {
          await txn.update(
            'workspace_members',
            {'role': role},
            where: 'workspace_id = ? AND user_id = ?',
            whereArgs: [workspaceId, userId],
          );
        }
      }
    });
  }

  Future<List<NotificationRecord>> loadNotifications({String? userId}) async {
    final rows = await _database.query(
      'notifications',
      where: userId != null ? 'user_id = ?' : null,
      whereArgs: userId != null ? [userId] : null,
      orderBy: 'created_at DESC',
      limit: 50,
    );
    return rows.map(NotificationRecord.fromMap).toList(growable: false);
  }

  Future<void> upsertNotifications(
    List<Map<String, Object?>> notifications,
  ) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await _database.transaction((txn) async {
      for (final n in notifications) {
        final id = (n['id'] as String?)?.trim();
        final workspaceId = (n['workspace_id'] as String?)?.trim();
        final userId = (n['user_id'] as String?)?.trim();
        final kind = (n['kind'] as String?)?.trim();
        if (id == null ||
            id.isEmpty ||
            workspaceId == null ||
            workspaceId.isEmpty ||
            userId == null ||
            userId.isEmpty ||
            kind == null ||
            kind.isEmpty) {
          continue;
        }
        // Only insert if referenced workspace and user exist locally.
        final wsExists = await txn.query(
          'workspaces',
          columns: ['id'],
          where: 'id = ?',
          whereArgs: [workspaceId],
          limit: 1,
        );
        final userExists = await txn.query(
          'users',
          columns: ['id'],
          where: 'id = ?',
          whereArgs: [userId],
          limit: 1,
        );
        if (wsExists.isEmpty || userExists.isEmpty) continue;

        final rawPayload = n['payload_json'];
        final payloadJson = rawPayload is String
            ? rawPayload
            : jsonEncode(rawPayload is Map ? rawPayload : const {});
        final createdAt = (n['created_at'] as String?) ?? now;
        final readAt = n['read_at'] as String?;
        final taskId = n['task_id'] as String?;

        final existing = await txn.query(
          'notifications',
          columns: ['id'],
          where: 'id = ?',
          whereArgs: [id],
          limit: 1,
        );
        if (existing.isEmpty) {
          await txn.insert('notifications', {
            'id': id,
            'workspace_id': workspaceId,
            'user_id': userId,
            'task_id': taskId,
            'kind': kind,
            'payload_json': payloadJson,
            'created_at': createdAt,
            'read_at': readAt,
          });
        } else {
          await txn.update(
            'notifications',
            {'payload_json': payloadJson, 'read_at': readAt},
            where: 'id = ?',
            whereArgs: [id],
          );
        }
      }
    });
  }

  Future<void> markNotificationRead(String notificationId) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await _database.update(
      'notifications',
      {'read_at': now},
      where: 'id = ? AND read_at IS NULL',
      whereArgs: [notificationId],
    );
  }

  Future<void> markAllNotificationsRead({String? userId}) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await _database.update(
      'notifications',
      {'read_at': now},
      where: userId != null ? 'user_id = ? AND read_at IS NULL' : 'read_at IS NULL',
      whereArgs: userId != null ? [userId] : null,
    );
  }

  Future<Map<String, List<Map<String, Object?>>>> loadWorkspaceSyncSnapshot(
    List<String> workspaceIds,
  ) async {
    if (workspaceIds.isEmpty) {
      return const {
        'projects': [],
        'tasks': [],
        'task_assignees': [],
        'task_tags': [],
        'task_tag_assignments': [],
        'task_comments': [],
      };
    }
    final placeholders = List.filled(workspaceIds.length, '?').join(',');
    final projects = await _database.rawQuery(
      'SELECT * FROM projects WHERE workspace_id IN ($placeholders)',
      workspaceIds,
    );
    final tasks = await _database.rawQuery(
      'SELECT * FROM tasks WHERE workspace_id IN ($placeholders)',
      workspaceIds,
    );
    final tags = await _database.rawQuery(
      'SELECT * FROM task_tags WHERE workspace_id IN ($placeholders)',
      workspaceIds,
    );
    final taskIds = tasks
        .map((t) => t['id'] as String?)
        .whereType<String>()
        .toList(growable: false);
    if (taskIds.isEmpty) {
      return {
        'projects': projects,
        'tasks': tasks,
        'task_assignees': const [],
        'task_tags': tags,
        'task_tag_assignments': const [],
        'task_comments': const [],
      };
    }
    final taskPlaceholders = List.filled(taskIds.length, '?').join(',');
    final assignees = await _database.rawQuery(
      'SELECT * FROM task_assignees WHERE task_id IN ($taskPlaceholders)',
      taskIds,
    );
    final tagAssignments = await _database.rawQuery(
      'SELECT * FROM task_tag_assignments WHERE task_id IN ($taskPlaceholders)',
      taskIds,
    );
    final comments = await _database.rawQuery(
      'SELECT * FROM task_comments WHERE task_id IN ($taskPlaceholders)',
      taskIds,
    );
    return {
      'projects': projects,
      'tasks': tasks,
      'task_assignees': assignees,
      'task_tags': tags,
      'task_tag_assignments': tagAssignments,
      'task_comments': comments,
    };
  }

  /// Applies remote rows from Supabase into local SQLite. Returns `true` if any
  /// local rows were inserted or updated.
  Future<bool> applyRemoteWorkspaceContent({
    required List<Map<String, Object?>> projects,
    required List<Map<String, Object?>> tasks,
    required Map<String, List<Map<String, Object?>>> taskAssigneesByTask,
    required List<Map<String, Object?>> tags,
    required Map<String, List<String>> tagIdsByTask,
    required List<Map<String, Object?>> comments,
  }) async {
    var changed = false;
    final now = DateTime.now().toUtc().toIso8601String();
    await _database.transaction((txn) async {
      // 1. Projects
      for (final pRow in projects) {
        final id = (pRow['id'] as String?)?.trim();
        final wsId = (pRow['workspace_id'] as String?)?.trim();
        if (id == null || id.isEmpty || wsId == null || wsId.isEmpty) continue;
        final existing = await txn.query(
          'projects',
          columns: ['id', 'updated_at', 'version'],
          where: 'id = ?',
          whereArgs: [id],
          limit: 1,
        );
        final row = <String, Object?>{
          'id': id,
          'workspace_id': wsId,
          'name': (pRow['name'] as String?) ?? 'Untitled project',
          'description': (pRow['description'] as String?) ?? '',
          'icon': pRow['icon'] as String?,
          'status': (pRow['status'] as String?) ?? 'active',
          'priority': (pRow['priority'] as String?) ?? 'normal',
          'starts_at': pRow['starts_at'] as String?,
          'due_at': pRow['due_at'] as String?,
          'created_at': (pRow['created_at'] as String?) ?? now,
          'updated_at': (pRow['updated_at'] as String?) ?? now,
          'version': (pRow['version'] as int?) ?? 1,
          'deleted_at': pRow['deleted_at'] as String?,
        };
        if (existing.isEmpty) {
          await txn.insert('projects', row);
          changed = true;
        } else {
          await txn.update('projects', row, where: 'id = ?', whereArgs: [id]);
          changed = true;
        }
      }

      // 2. Tasks (parents first, then subtasks so parent_task_id FK holds)
      final orderedTasks = [
        ...tasks.where((t) => t['parent_task_id'] == null),
        ...tasks.where((t) => t['parent_task_id'] != null),
      ];
      for (final tRow in orderedTasks) {
        final id = (tRow['id'] as String?)?.trim();
        final wsId = (tRow['workspace_id'] as String?)?.trim();
        if (id == null || id.isEmpty || wsId == null || wsId.isEmpty) continue;

        final createdBy = await _existingUserOrNull(txn, tRow['created_by'] as String?);
        final modifiedBy = await _existingUserOrNull(txn, tRow['modified_by'] as String?);

        final existing = await txn.query(
          'tasks',
          columns: ['id'],
          where: 'id = ?',
          whereArgs: [id],
          limit: 1,
        );
        final row = <String, Object?>{
          'id': id,
          'workspace_id': wsId,
          'project_id': tRow['project_id'] as String?,
          'parent_task_id': tRow['parent_task_id'] as String?,
          'title': (tRow['title'] as String?) ?? 'Untitled task',
          'description': (tRow['description'] as String?) ?? '',
          'status': (tRow['status'] as String?) ?? 'backlog',
          'priority': (tRow['priority'] as String?) ?? 'normal',
          'due_at': tRow['due_at'] as String?,
          'created_by': createdBy,
          'modified_by': modifiedBy,
          'created_at': (tRow['created_at'] as String?) ?? now,
          'updated_at': (tRow['updated_at'] as String?) ?? now,
          'version': (tRow['version'] as int?) ?? 1,
          'deleted_at': tRow['deleted_at'] as String?,
        };
        if (existing.isEmpty) {
          await txn.insert('tasks', row);
          changed = true;
        } else {
          await txn.update('tasks', row, where: 'id = ?', whereArgs: [id]);
          changed = true;
        }
      }

      // 3. Task assignees for synced tasks
      for (final entry in taskAssigneesByTask.entries) {
        final taskId = entry.key;
        final taskExists = await txn.query(
          'tasks',
          columns: ['id'],
          where: 'id = ?',
          whereArgs: [taskId],
          limit: 1,
        );
        if (taskExists.isEmpty) continue;
        await txn.delete(
          'task_assignees',
          where: 'task_id = ?',
          whereArgs: [taskId],
        );
        for (final aRow in entry.value) {
          final userId = await _existingUserOrNull(txn, aRow['user_id'] as String?);
          if (userId == null) continue;
          await txn.insert('task_assignees', {
            'task_id': taskId,
            'user_id': userId,
            'assigned_at': (aRow['assigned_at'] as String?) ?? now,
          });
          changed = true;
        }
      }

      // 4. Tags
      for (final tagRow in tags) {
        final id = (tagRow['id'] as String?)?.trim();
        final wsId = (tagRow['workspace_id'] as String?)?.trim();
        final name = (tagRow['name'] as String?)?.trim();
        if (id == null ||
            id.isEmpty ||
            wsId == null ||
            wsId.isEmpty ||
            name == null ||
            name.isEmpty) {
          continue;
        }
        final existingById = await txn.query(
          'task_tags',
          columns: ['id'],
          where: 'id = ?',
          whereArgs: [id],
          limit: 1,
        );
        if (existingById.isNotEmpty) {
          await txn.update(
            'task_tags',
            {'name': name, 'color': tagRow['color'] as String?},
            where: 'id = ?',
            whereArgs: [id],
          );
        } else {
          final existingByName = await txn.query(
            'task_tags',
            columns: ['id'],
            where: 'workspace_id = ? AND name = ?',
            whereArgs: [wsId, name],
            limit: 1,
          );
          if (existingByName.isEmpty) {
            await txn.insert('task_tags', {
              'id': id,
              'workspace_id': wsId,
              'name': name,
              'color': tagRow['color'] as String?,
            });
            changed = true;
          }
        }
      }

      // 5. Tag assignments
      for (final entry in tagIdsByTask.entries) {
        final taskId = entry.key;
        final taskExists = await txn.query(
          'tasks',
          columns: ['id'],
          where: 'id = ?',
          whereArgs: [taskId],
          limit: 1,
        );
        if (taskExists.isEmpty) continue;
        await txn.delete(
          'task_tag_assignments',
          where: 'task_id = ?',
          whereArgs: [taskId],
        );
        for (final tagId in entry.value) {
          final tagExists = await txn.query(
            'task_tags',
            columns: ['id'],
            where: 'id = ?',
            whereArgs: [tagId],
            limit: 1,
          );
          if (tagExists.isEmpty) continue;
          await txn.insert('task_tag_assignments', {
            'task_id': taskId,
            'tag_id': tagId,
          });
          changed = true;
        }
      }

      // 6. Comments
      for (final cRow in comments) {
        final id = (cRow['id'] as String?)?.trim();
        final taskId = (cRow['task_id'] as String?)?.trim();
        final authorId = await _existingUserOrNull(txn, cRow['author_id'] as String?);
        if (id == null ||
            id.isEmpty ||
            taskId == null ||
            taskId.isEmpty ||
            authorId == null) {
          continue;
        }
        final taskExists = await txn.query(
          'tasks',
          columns: ['id'],
          where: 'id = ?',
          whereArgs: [taskId],
          limit: 1,
        );
        if (taskExists.isEmpty) continue;
        final existing = await txn.query(
          'task_comments',
          columns: ['id'],
          where: 'id = ?',
          whereArgs: [id],
          limit: 1,
        );
        final row = <String, Object?>{
          'id': id,
          'task_id': taskId,
          'author_id': authorId,
          'body': (cRow['body'] as String?) ?? '',
          'created_at': (cRow['created_at'] as String?) ?? now,
          'updated_at': (cRow['updated_at'] as String?) ?? now,
          'version': (cRow['version'] as int?) ?? 1,
          'deleted_at': cRow['deleted_at'] as String?,
        };
        if (existing.isEmpty) {
          await txn.insert('task_comments', row);
          changed = true;
        } else {
          await txn.update('task_comments', row, where: 'id = ?', whereArgs: [id]);
          changed = true;
        }
      }
    });
    return changed;
  }

  Future<String?> _existingUserOrNull(
    sqflite.DatabaseExecutor txn,
    String? userId,
  ) async {
    final trimmed = userId?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    final rows = await txn.query(
      'users',
      columns: ['id'],
      where: 'id = ?',
      whereArgs: [trimmed],
      limit: 1,
    );
    return rows.isNotEmpty ? trimmed : null;
  }

  Future<void> clearLocalData() async {
    await _database.transaction((txn) async {
      for (final table in [
        'saved_views',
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
