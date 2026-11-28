import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

final localDatabaseProvider = Provider<LocalDatabase>((ref) {
  throw StateError('LocalDatabase must be initialized before runApp.');
});

final dashboardSummaryProvider = FutureProvider<DashboardSummary>((ref) {
  return ref.watch(localDatabaseProvider).loadDashboardSummary();
});

final taskListProvider = FutureProvider.family<List<TaskRecord>, bool>((
  ref,
  assignedToMe,
) {
  return ref.watch(localDatabaseProvider).loadTasks(assignedToMe: assignedToMe);
});

class TaskRecord {
  const TaskRecord({
    required this.id,
    required this.title,
    required this.description,
    required this.status,
    required this.priority,
    required this.dueAt,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String description;
  final String status;
  final String priority;
  final DateTime? dueAt;
  final DateTime updatedAt;

  factory TaskRecord.fromMap(Map<String, Object?> row) => TaskRecord(
    id: row['id']! as String,
    title: row['title']! as String,
    description: row['description']! as String,
    status: row['status']! as String,
    priority: row['priority']! as String,
    dueAt: row['due_at'] == null
        ? null
        : DateTime.parse(row['due_at']! as String).toLocal(),
    updatedAt: DateTime.parse(row['updated_at']! as String).toLocal(),
  );
}

class DashboardSummary {
  const DashboardSummary({
    required this.workspaceName,
    required this.activeTasks,
    required this.completedTasks,
    required this.overdueTasks,
    required this.activeProjects,
  });

  final String workspaceName;
  final int activeTasks;
  final int completedTasks;
  final int overdueTasks;
  final int activeProjects;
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

  Future<DashboardSummary> loadDashboardSummary() async {
    final workspaces = await _database.query(
      'workspaces',
      columns: ['id', 'name'],
      where: 'deleted_at IS NULL',
      orderBy: 'created_at ASC',
      limit: 1,
    );
    final workspace = workspaces.first;
    final workspaceId = workspace['id']! as String;
    final taskRows = await _database.rawQuery(
      '''
      SELECT
        COUNT(CASE WHEN status != 'completed' THEN 1 END) AS active,
        COUNT(CASE WHEN status = 'completed' THEN 1 END) AS completed,
        COUNT(CASE WHEN status != 'completed' AND due_at < ? THEN 1 END) AS overdue
      FROM tasks
      WHERE workspace_id = ? AND deleted_at IS NULL
    ''',
      [DateTime.now().toUtc().toIso8601String(), workspaceId],
    );
    final projectRows = await _database.rawQuery(
      '''
      SELECT COUNT(*) AS total FROM projects
      WHERE workspace_id = ? AND deleted_at IS NULL AND status = 'active'
    ''',
      [workspaceId],
    );

    return DashboardSummary(
      workspaceName: workspace['name']! as String,
      activeTasks: taskRows.single['active']! as int,
      completedTasks: taskRows.single['completed']! as int,
      overdueTasks: taskRows.single['overdue']! as int,
      activeProjects: projectRows.single['total']! as int,
    );
  }

  Future<List<TaskRecord>> loadTasks({required bool assignedToMe}) async {
    final workspace = await _database.query(
      'workspaces',
      columns: ['id'],
      where: 'deleted_at IS NULL',
      orderBy: 'created_at ASC',
      limit: 1,
    );
    final workspaceId = workspace.single['id']! as String;
    final rows = await _database.rawQuery('''
      SELECT tasks.* FROM tasks
      ${assignedToMe ? 'INNER JOIN task_assignees ON task_assignees.task_id = tasks.id' : ''}
      WHERE tasks.workspace_id = ?
        AND tasks.deleted_at IS NULL
        ${assignedToMe ? 'AND task_assignees.user_id = (SELECT user_id FROM workspace_members WHERE workspace_id = ? LIMIT 1)' : ''}
      ORDER BY CASE tasks.status
        WHEN 'in_progress' THEN 0
        WHEN 'todo' THEN 1
        WHEN 'in_review' THEN 2
        WHEN 'backlog' THEN 3
        ELSE 4
      END, tasks.due_at IS NULL, tasks.due_at, tasks.updated_at DESC
    ''', assignedToMe ? [workspaceId, workspaceId] : [workspaceId]);
    return rows.map(TaskRecord.fromMap).toList(growable: false);
  }

  Future<void> createTask({
    required String title,
    required String description,
    required String priority,
    required String status,
    DateTime? dueAt,
  }) async {
    final normalizedTitle = title.trim();
    if (normalizedTitle.isEmpty) {
      throw ArgumentError('A task title is required.');
    }
    if (normalizedTitle.runes.length > 200) {
      throw ArgumentError('Task titles can contain up to 200 characters.');
    }
    const statuses = {
      'backlog',
      'todo',
      'in_progress',
      'in_review',
      'completed',
    };
    const priorities = {'low', 'normal', 'high', 'urgent'};
    if (!statuses.contains(status) || !priorities.contains(priority)) {
      throw ArgumentError('Choose a valid task status and priority.');
    }

    final workspace = await _database.query(
      'workspaces',
      columns: ['id'],
      where: 'deleted_at IS NULL',
      orderBy: 'created_at ASC',
      limit: 1,
    );
    final workspaceId = workspace.single['id']! as String;
    final member = await _database.query(
      'workspace_members',
      columns: ['user_id'],
      where: 'workspace_id = ?',
      whereArgs: [workspaceId],
      limit: 1,
    );
    final userId = member.single['user_id']! as String;
    final now = DateTime.now().toUtc().toIso8601String();
    final taskId = _uuid.v4();
    await _database.transaction((txn) async {
      await txn.insert('tasks', {
        'id': taskId,
        'workspace_id': workspaceId,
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
      await txn.insert('task_assignees', {
        'task_id': taskId,
        'user_id': userId,
        'assigned_at': now,
      });
    });
  }

  Future<void> updateTask({
    required String id,
    required String title,
    required String description,
    required String priority,
    required String status,
    DateTime? dueAt,
  }) async {
    final normalizedTitle = title.trim();
    if (normalizedTitle.isEmpty || normalizedTitle.runes.length > 200) {
      throw ArgumentError('Enter a task title with up to 200 characters.');
    }
    final task = await _database.query(
      'tasks',
      columns: ['version'],
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
      limit: 1,
    );
    if (task.isEmpty) return;
    final user = await _database.query('users', columns: ['id'], limit: 1);
    final now = DateTime.now().toUtc().toIso8601String();
    await _database.update(
      'tasks',
      {
        'title': normalizedTitle,
        'description': description.trim(),
        'priority': priority,
        'status': status,
        'due_at': dueAt?.toUtc().toIso8601String(),
        'modified_by': user.single['id'],
        'updated_at': now,
        'version': (task.single['version']! as int) + 1,
      },
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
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

      final now = DateTime.now().toUtc().toIso8601String();
      final userId = _uuid.v4();
      final workspaceId = _uuid.v4();
      await txn.insert('users', {
        'id': userId,
        'display_name': 'You',
        'created_at': now,
      });
      await txn.insert('workspaces', {
        'id': workspaceId,
        'name': 'Personal Workspace',
        'created_at': now,
        'updated_at': now,
      });
      await txn.insert('workspace_members', {
        'workspace_id': workspaceId,
        'user_id': userId,
        'role': 'owner',
        'joined_at': now,
      });
    });
  }
}
