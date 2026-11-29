import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import 'local_database.dart';
import 'supabase_config.dart';

class SupabaseRemoteException implements Exception {
  const SupabaseRemoteException(this.message);

  final String message;

  @override
  String toString() => message;
}

class SupabaseSyncSummary {
  const SupabaseSyncSummary({
    required this.workspaceCount,
    required this.notificationCount,
    required this.unreadCount,
  });

  final int workspaceCount;
  final int notificationCount;
  final int unreadCount;
}

class SupabaseRemoteService {
  SupabaseRemoteService({this.client});

  final http.Client? client;

  Map<String, String> _headers(
    SupabaseConfig config, {
    String? prefer,
  }) {
    final session = config.session;
    if (!config.isAuthenticated || session == null) {
      throw const SupabaseRemoteException(
        'Sign in to your Supabase account in Settings first.',
      );
    }
    return {
      'apikey': config.publicKey.trim(),
      'Authorization': 'Bearer ${session.accessToken}',
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Prefer': ?prefer,
    };
  }

  Uri _restUri(
    SupabaseConfig config,
    String path, [
    Map<String, String>? queryParameters,
  ]) {
    final base = Uri.parse(config.projectUrl.trim()).resolve('/rest/v1/$path');
    if (queryParameters == null || queryParameters.isEmpty) return base;
    return base.replace(queryParameters: queryParameters);
  }

  Future<void> ensureWorkspaceOnRemote(
    SupabaseConfig config,
    WorkspaceRecord workspace,
  ) async {
    if (!config.isAuthenticated || !workspace.isOnline) return;
    final httpClient = client ?? http.Client();
    final shouldClose = client == null;
    try {
      final check = await httpClient
          .get(
            _restUri(config, 'workspaces', {
              'id': 'eq.${workspace.id}',
              'select': 'id',
            }),
            headers: _headers(config),
          )
          .timeout(const Duration(seconds: 12));

      if (check.statusCode >= 200 && check.statusCode < 300) {
        final rows = _decodeJsonList(check.body);
        if (rows.isNotEmpty) return;
      }

      final createWs = await httpClient
          .post(
            _restUri(config, 'workspaces'),
            headers: _headers(config, prefer: 'return=minimal'),
            body: jsonEncode({
              'id': workspace.id,
              'name': workspace.name,
              'kind': 'shared',
              'created_at': workspace.createdAt.toUtc().toIso8601String(),
              'updated_at': workspace.updatedAt.toUtc().toIso8601String(),
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (createWs.statusCode >= 400 && createWs.statusCode != 409) {
        throw SupabaseRemoteException(
          _extractError(createWs.body, createWs.statusCode),
        );
      }

      final addOwner = await httpClient
          .post(
            _restUri(config, 'workspace_members'),
            headers: _headers(config, prefer: 'return=minimal'),
            body: jsonEncode({
              'workspace_id': workspace.id,
              'user_id': config.session!.userId,
              'role': 'owner',
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (addOwner.statusCode >= 400 && addOwner.statusCode != 409) {
        throw SupabaseRemoteException(
          _extractError(addOwner.body, addOwner.statusCode),
        );
      }
    } on SupabaseRemoteException {
      rethrow;
    } on TimeoutException {
      throw const SupabaseRemoteException(
        'Timed out syncing workspace with Supabase.',
      );
    } on http.ClientException catch (error) {
      throw SupabaseRemoteException(
        'Could not reach Supabase (${error.message}).',
      );
    } finally {
      if (shouldClose) httpClient.close();
    }
  }

  /// Adds [userId] to [workspace] in Supabase and sends them a
  /// `workspace_invite` notification. Returns the invited user's display name
  /// from `public.users`.
  Future<String> inviteMemberByUuid({
    required SupabaseConfig config,
    required WorkspaceRecord workspace,
    required String userId,
    required String role,
  }) async {
    if (!config.isAuthenticated) {
      throw const SupabaseRemoteException(
        'Sign in to your Supabase account in Settings first.',
      );
    }
    final normalizedUuid = userId.trim().toLowerCase();
    await ensureWorkspaceOnRemote(config, workspace);

    final httpClient = client ?? http.Client();
    final shouldClose = client == null;
    try {
      final userRes = await httpClient
          .get(
            _restUri(config, 'users', {
              'id': 'eq.$normalizedUuid',
              'select': 'id,display_name',
            }),
            headers: _headers(config),
          )
          .timeout(const Duration(seconds: 12));

      if (userRes.statusCode < 200 || userRes.statusCode >= 300) {
        throw SupabaseRemoteException(
          _extractError(userRes.body, userRes.statusCode),
        );
      }
      final users = _decodeJsonList(userRes.body);
      if (users.isEmpty) {
        throw const SupabaseRemoteException(
          'No Supabase account found for that UUID. Ask them to sign in first.',
        );
      }
      final remoteDisplayName =
          ((users.first['display_name'] as String?)?.trim().isNotEmpty == true)
          ? (users.first['display_name']! as String).trim()
          : 'Member ${normalizedUuid.substring(0, 8)}';

      final memberRes = await httpClient
          .post(
            _restUri(config, 'workspace_members'),
            headers: _headers(config, prefer: 'return=minimal'),
            body: jsonEncode({
              'workspace_id': workspace.id,
              'user_id': normalizedUuid,
              'role': role,
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (memberRes.statusCode == 409) {
        throw const SupabaseRemoteException(
          'This member is already in the workspace.',
        );
      }
      if (memberRes.statusCode < 200 || memberRes.statusCode >= 300) {
        throw SupabaseRemoteException(
          _extractError(memberRes.body, memberRes.statusCode),
        );
      }

      // Create workspace invite notification for the added member.
      await httpClient
          .post(
            _restUri(config, 'notifications'),
            headers: _headers(config, prefer: 'return=minimal'),
            body: jsonEncode({
              'workspace_id': workspace.id,
              'user_id': normalizedUuid,
              'kind': 'workspace_invite',
              'payload_json': {
                'workspace_name': workspace.name,
                'invited_by': config.session!.displayName,
                'role': role,
              },
            }),
          )
          .timeout(const Duration(seconds: 12));

      return remoteDisplayName;
    } on SupabaseRemoteException {
      rethrow;
    } on TimeoutException {
      throw const SupabaseRemoteException(
        'Timed out inviting member on Supabase.',
      );
    } on http.ClientException catch (error) {
      throw SupabaseRemoteException(
        'Could not reach Supabase (${error.message}).',
      );
    } finally {
      if (shouldClose) httpClient.close();
    }
  }

  Future<void> updateRemoteMemberRole({
    required SupabaseConfig config,
    required String workspaceId,
    required String userId,
    required String role,
  }) async {
    if (!config.isAuthenticated) return;
    final httpClient = client ?? http.Client();
    final shouldClose = client == null;
    try {
      await httpClient
          .patch(
            _restUri(config, 'workspace_members', {
              'workspace_id': 'eq.$workspaceId',
              'user_id': 'eq.$userId',
            }),
            headers: _headers(config, prefer: 'return=minimal'),
            body: jsonEncode({'role': role}),
          )
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      // Local change still succeeds; will reconcile on next sync.
    } finally {
      if (shouldClose) httpClient.close();
    }
  }

  Future<void> removeRemoteMember({
    required SupabaseConfig config,
    required String workspaceId,
    required String userId,
  }) async {
    if (!config.isAuthenticated) return;
    final httpClient = client ?? http.Client();
    final shouldClose = client == null;
    try {
      await httpClient
          .delete(
            _restUri(config, 'workspace_members', {
              'workspace_id': 'eq.$workspaceId',
              'user_id': 'eq.$userId',
            }),
            headers: _headers(config, prefer: 'return=minimal'),
          )
          .timeout(const Duration(seconds: 10));
    } catch (_) {
    } finally {
      if (shouldClose) httpClient.close();
    }
  }

  Future<void> renameRemoteWorkspace({
    required SupabaseConfig config,
    required String workspaceId,
    required String name,
  }) async {
    if (!config.isAuthenticated) return;
    final httpClient = client ?? http.Client();
    final shouldClose = client == null;
    try {
      await httpClient
          .patch(
            _restUri(config, 'workspaces', {'id': 'eq.$workspaceId'}),
            headers: _headers(config, prefer: 'return=minimal'),
            body: jsonEncode({
              'name': name.trim(),
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            }),
          )
          .timeout(const Duration(seconds: 10));
    } catch (_) {
    } finally {
      if (shouldClose) httpClient.close();
    }
  }

  Future<SupabaseSyncSummary?> syncOnlineWorkspacesAndNotifications({
    required SupabaseConfig config,
    required LocalDatabase db,
  }) async {
    if (!config.isAuthenticated) return null;
    final httpClient = client ?? http.Client();
    final shouldClose = client == null;
    try {
      final wsRes = await httpClient
          .get(
            _restUri(config, 'workspaces', {
              'deleted_at': 'is.null',
              'select': 'id,name,kind,created_at,updated_at',
            }),
            headers: _headers(config),
          )
          .timeout(const Duration(seconds: 12));

      if (wsRes.statusCode < 200 || wsRes.statusCode >= 300) {
        return null;
      }

      final remoteWorkspaces = _decodeJsonList(wsRes.body);
      final workspaceIds = remoteWorkspaces
          .map((w) => (w['id'] as String?)?.trim())
          .whereType<String>()
          .where((id) => id.isNotEmpty)
          .toList(growable: false);

      final flattenedMembers = <Map<String, Object?>>[];
      if (workspaceIds.isNotEmpty) {
        final membersRes = await httpClient
            .get(
              _restUri(config, 'workspace_members', {
                'workspace_id': 'in.(${workspaceIds.join(',')})',
                'select':
                    'workspace_id,user_id,role,joined_at,users(display_name)',
              }),
              headers: _headers(config),
            )
            .timeout(const Duration(seconds: 12));

        if (membersRes.statusCode >= 200 && membersRes.statusCode < 300) {
          for (final row in _decodeJsonList(membersRes.body)) {
            final nestedUser = row['users'];
            final displayName = nestedUser is Map
                ? nestedUser['display_name'] as String?
                : null;
            flattenedMembers.add({
              'workspace_id': row['workspace_id'],
              'user_id': row['user_id'],
              'role': row['role'],
              'joined_at': row['joined_at'],
              'display_name': displayName,
            });
          }
        }
      }

      await db.upsertRemoteWorkspacesAndMembers(
        workspaces: remoteWorkspaces,
        members: flattenedMembers,
      );

      if (workspaceIds.isNotEmpty) {
        await _syncWorkspaceContent(
          httpClient: httpClient,
          config: config,
          db: db,
          workspaceIds: workspaceIds,
        );
      }

      final notifRes = await httpClient
          .get(
            _restUri(config, 'notifications', {
              'order': 'created_at.desc',
              'limit': '50',
              'select':
                  'id,workspace_id,user_id,task_id,kind,payload_json,created_at,read_at',
            }),
            headers: _headers(config),
          )
          .timeout(const Duration(seconds: 12));

      var remoteNotifications = <Map<String, Object?>>[];
      if (notifRes.statusCode >= 200 && notifRes.statusCode < 300) {
        remoteNotifications = _decodeJsonList(notifRes.body);
        await db.upsertNotifications(remoteNotifications);
      }

      final unreadCount = remoteNotifications
          .where((n) => n['read_at'] == null)
          .length;

      return SupabaseSyncSummary(
        workspaceCount: remoteWorkspaces.length,
        notificationCount: remoteNotifications.length,
        unreadCount: unreadCount,
      );
    } catch (_) {
      return null;
    } finally {
      if (shouldClose) httpClient.close();
    }
  }

  Future<void> _syncWorkspaceContent({
    required http.Client httpClient,
    required SupabaseConfig config,
    required LocalDatabase db,
    required List<String> workspaceIds,
  }) async {
    final wsFilter = 'in.(${workspaceIds.join(',')})';
    final currentUserId = config.session!.userId;
    final snapshot = await db.loadWorkspaceSyncSnapshot(workspaceIds);

    final localProjects = snapshot['projects'] ?? const [];
    final localTasks = snapshot['tasks'] ?? const [];
    final localAssignees = snapshot['task_assignees'] ?? const [];
    final localTags = snapshot['task_tags'] ?? const [];
    final localTagAssignments = snapshot['task_tag_assignments'] ?? const [];
    final localComments = snapshot['task_comments'] ?? const [];

    // Fetch remote projects, tasks, and tags in parallel.
    final results = await Future.wait([
      httpClient
          .get(
            _restUri(config, 'projects', {
              'workspace_id': wsFilter,
              'select':
                  'id,workspace_id,name,description,icon,status,priority,starts_at,due_at,created_at,updated_at,version,deleted_at',
            }),
            headers: _headers(config),
          )
          .timeout(const Duration(seconds: 12)),
      httpClient
          .get(
            _restUri(config, 'tasks', {
              'workspace_id': wsFilter,
              'select':
                  'id,workspace_id,project_id,parent_task_id,title,description,status,priority,due_at,created_by,modified_by,created_at,updated_at,version,deleted_at',
            }),
            headers: _headers(config),
          )
          .timeout(const Duration(seconds: 12)),
      httpClient
          .get(
            _restUri(config, 'task_tags', {
              'workspace_id': wsFilter,
              'select': 'id,workspace_id,name,color',
            }),
            headers: _headers(config),
          )
          .timeout(const Duration(seconds: 12)),
    ]);

    final remoteProjects = results[0].statusCode >= 200 && results[0].statusCode < 300
        ? _decodeJsonList(results[0].body)
        : const <Map<String, Object?>>[];
    final remoteTasks = results[1].statusCode >= 200 && results[1].statusCode < 300
        ? _decodeJsonList(results[1].body)
        : const <Map<String, Object?>>[];
    final remoteTags = results[2].statusCode >= 200 && results[2].statusCode < 300
        ? _decodeJsonList(results[2].body)
        : const <Map<String, Object?>>[];

    // 1. Reconcile projects
    final remoteProjectsById = {
      for (final p in remoteProjects)
        if (p['id'] is String) p['id']! as String: p,
    };
    final localProjectsById = {
      for (final p in localProjects)
        if (p['id'] is String) p['id']! as String: p,
    };

    for (final lp in localProjects) {
      final id = lp['id'] as String?;
      if (id == null) continue;
      final rp = remoteProjectsById[id];
      final body = {
        'id': id,
        'workspace_id': lp['workspace_id'],
        'name': lp['name'],
        'description': lp['description'] ?? '',
        'icon': lp['icon'],
        'status': lp['status'] ?? 'active',
        'priority': lp['priority'] ?? 'normal',
        'starts_at': lp['starts_at'],
        'due_at': lp['due_at'],
        'created_at': lp['created_at'],
        'updated_at': lp['updated_at'],
        'version': lp['version'] ?? 1,
        'deleted_at': lp['deleted_at'],
      };
      if (rp == null) {
        await httpClient
            .post(
              _restUri(config, 'projects'),
              headers: _headers(config, prefer: 'return=minimal'),
              body: jsonEncode(body),
            )
            .timeout(const Duration(seconds: 12));
      } else if (_isLocalNewer(lp, rp)) {
        await httpClient
            .patch(
              _restUri(config, 'projects', {'id': 'eq.$id'}),
              headers: _headers(config, prefer: 'return=minimal'),
              body: jsonEncode(body),
            )
            .timeout(const Duration(seconds: 12));
      }
    }

    final projectsToApplyLocally = <Map<String, Object?>>[];
    for (final rp in remoteProjects) {
      final id = rp['id'] as String?;
      if (id == null) continue;
      final lp = localProjectsById[id];
      if (lp == null || _isRemoteNewer(lp, rp)) {
        projectsToApplyLocally.add(rp);
      }
    }

    // 2. Reconcile tasks (parents before subtasks)
    final remoteTasksById = {
      for (final t in remoteTasks)
        if (t['id'] is String) t['id']! as String: t,
    };
    final localTasksById = {
      for (final t in localTasks)
        if (t['id'] is String) t['id']! as String: t,
    };

    final orderedLocalTasks = [
      ...localTasks.where((t) => t['parent_task_id'] == null),
      ...localTasks.where((t) => t['parent_task_id'] != null),
    ];
    final pushedTaskIds = <String>{};

    for (final lt in orderedLocalTasks) {
      final id = lt['id'] as String?;
      if (id == null) continue;
      final rt = remoteTasksById[id];
      final body = {
        'id': id,
        'workspace_id': lt['workspace_id'],
        'project_id': lt['project_id'],
        'parent_task_id': lt['parent_task_id'],
        'title': lt['title'],
        'description': lt['description'] ?? '',
        'status': lt['status'] ?? 'backlog',
        'priority': lt['priority'] ?? 'normal',
        'due_at': lt['due_at'],
        'created_by': _sanitizeUuid(lt['created_by'] as String?, currentUserId),
        'modified_by': _sanitizeUuid(lt['modified_by'] as String?, currentUserId),
        'created_at': lt['created_at'],
        'updated_at': lt['updated_at'],
        'version': lt['version'] ?? 1,
        'deleted_at': lt['deleted_at'],
      };
      if (rt == null) {
        final res = await httpClient
            .post(
              _restUri(config, 'tasks'),
              headers: _headers(config, prefer: 'return=minimal'),
              body: jsonEncode(body),
            )
            .timeout(const Duration(seconds: 12));
        if (res.statusCode >= 200 && res.statusCode < 300) {
          pushedTaskIds.add(id);
        }
      } else if (_isLocalNewer(lt, rt)) {
        final res = await httpClient
            .patch(
              _restUri(config, 'tasks', {'id': 'eq.$id'}),
              headers: _headers(config, prefer: 'return=minimal'),
              body: jsonEncode(body),
            )
            .timeout(const Duration(seconds: 12));
        if (res.statusCode >= 200 && res.statusCode < 300) {
          pushedTaskIds.add(id);
        }
      }
    }

    final tasksToApplyLocally = <Map<String, Object?>>[];
    final pulledTaskIds = <String>{};
    for (final rt in remoteTasks) {
      final id = rt['id'] as String?;
      if (id == null) continue;
      final lt = localTasksById[id];
      if (lt == null || _isRemoteNewer(lt, rt)) {
        tasksToApplyLocally.add(rt);
        pulledTaskIds.add(id);
      }
    }

    // 3. Reconcile tags
    final remoteTagsById = {
      for (final tag in remoteTags)
        if (tag['id'] is String) tag['id']! as String: tag,
    };
    for (final lTag in localTags) {
      final id = lTag['id'] as String?;
      if (id == null || remoteTagsById.containsKey(id)) continue;
      await httpClient
          .post(
            _restUri(config, 'task_tags'),
            headers: _headers(config, prefer: 'return=minimal'),
            body: jsonEncode({
              'id': id,
              'workspace_id': lTag['workspace_id'],
              'name': lTag['name'],
              'color': lTag['color'],
            }),
          )
          .timeout(const Duration(seconds: 10));
    }

    // 4. Fetch remote assignees, tag assignments, and comments for all remote tasks
    final allRemoteTaskIds = remoteTasksById.keys.toList(growable: false);
    var remoteAssignees = const <Map<String, Object?>>[];
    var remoteTagAssignments = const <Map<String, Object?>>[];
    var remoteComments = const <Map<String, Object?>>[];

    if (allRemoteTaskIds.isNotEmpty) {
      final taskFilter = 'in.(${allRemoteTaskIds.join(',')})';
      final childResults = await Future.wait([
        httpClient
            .get(
              _restUri(config, 'task_assignees', {
                'task_id': taskFilter,
                'select': 'task_id,user_id,assigned_at',
              }),
              headers: _headers(config),
            )
            .timeout(const Duration(seconds: 12)),
        httpClient
            .get(
              _restUri(config, 'task_tag_assignments', {
                'task_id': taskFilter,
                'select': 'task_id,tag_id',
              }),
              headers: _headers(config),
            )
            .timeout(const Duration(seconds: 12)),
        httpClient
            .get(
              _restUri(config, 'task_comments', {
                'task_id': taskFilter,
                'select':
                    'id,task_id,author_id,body,created_at,updated_at,version,deleted_at',
              }),
              headers: _headers(config),
            )
            .timeout(const Duration(seconds: 12)),
      ]);
      if (childResults[0].statusCode >= 200 && childResults[0].statusCode < 300) {
        remoteAssignees = _decodeJsonList(childResults[0].body);
      }
      if (childResults[1].statusCode >= 200 && childResults[1].statusCode < 300) {
        remoteTagAssignments = _decodeJsonList(childResults[1].body);
      }
      if (childResults[2].statusCode >= 200 && childResults[2].statusCode < 300) {
        remoteComments = _decodeJsonList(childResults[2].body);
      }
    }

    // Push assignees & tag assignments for locally pushed tasks
    for (final taskId in pushedTaskIds) {
      final desiredAssignees = localAssignees
          .where((a) => a['task_id'] == taskId)
          .where((a) => _isValidUuid(a['user_id'] as String?))
          .toList(growable: false);
      await httpClient
          .delete(
            _restUri(config, 'task_assignees', {'task_id': 'eq.$taskId'}),
            headers: _headers(config, prefer: 'return=minimal'),
          )
          .timeout(const Duration(seconds: 10));
      for (final a in desiredAssignees) {
        await httpClient
            .post(
              _restUri(config, 'task_assignees'),
              headers: _headers(config, prefer: 'return=minimal'),
              body: jsonEncode({
                'task_id': taskId,
                'user_id': a['user_id'],
                'assigned_at': a['assigned_at'],
              }),
            )
            .timeout(const Duration(seconds: 10));
      }

      final desiredTags = localTagAssignments
          .where((ta) => ta['task_id'] == taskId)
          .toList(growable: false);
      await httpClient
          .delete(
            _restUri(config, 'task_tag_assignments', {'task_id': 'eq.$taskId'}),
            headers: _headers(config, prefer: 'return=minimal'),
          )
          .timeout(const Duration(seconds: 10));
      for (final ta in desiredTags) {
        await httpClient
            .post(
              _restUri(config, 'task_tag_assignments'),
              headers: _headers(config, prefer: 'return=minimal'),
              body: jsonEncode({
                'task_id': taskId,
                'tag_id': ta['tag_id'],
              }),
            )
            .timeout(const Duration(seconds: 10));
      }
    }

    // Reconcile comments (only push comments authored by current user due to RLS)
    final remoteCommentsById = {
      for (final c in remoteComments)
        if (c['id'] is String) c['id']! as String: c,
    };
    final localCommentsById = {
      for (final c in localComments)
        if (c['id'] is String) c['id']! as String: c,
    };
    for (final lc in localComments) {
      final id = lc['id'] as String?;
      if (id == null) continue;
      final authorId = _sanitizeUuid(lc['author_id'] as String?, currentUserId);
      if (authorId != currentUserId) continue;
      final rc = remoteCommentsById[id];
      final body = {
        'id': id,
        'task_id': lc['task_id'],
        'author_id': currentUserId,
        'body': lc['body'],
        'created_at': lc['created_at'],
        'updated_at': lc['updated_at'],
        'version': lc['version'] ?? 1,
        'deleted_at': lc['deleted_at'],
      };
      if (rc == null) {
        await httpClient
            .post(
              _restUri(config, 'task_comments'),
              headers: _headers(config, prefer: 'return=minimal'),
              body: jsonEncode(body),
            )
            .timeout(const Duration(seconds: 10));
      } else if (_isLocalNewer(lc, rc)) {
        await httpClient
            .patch(
              _restUri(config, 'task_comments', {'id': 'eq.$id'}),
              headers: _headers(config, prefer: 'return=minimal'),
              body: jsonEncode(body),
            )
            .timeout(const Duration(seconds: 10));
      }
    }

    final commentsToApplyLocally = <Map<String, Object?>>[];
    for (final rc in remoteComments) {
      final id = rc['id'] as String?;
      if (id == null) continue;
      final lc = localCommentsById[id];
      if (lc == null || _isRemoteNewer(lc, rc)) {
        commentsToApplyLocally.add(rc);
      }
    }

    // Group remote assignees & tag assignments for pulled tasks
    final assigneesByTask = <String, List<Map<String, Object?>>>{};
    for (final taskId in pulledTaskIds) {
      assigneesByTask[taskId] = remoteAssignees
          .where((a) => a['task_id'] == taskId)
          .toList(growable: false);
    }
    final tagIdsByTask = <String, List<String>>{};
    for (final taskId in pulledTaskIds) {
      tagIdsByTask[taskId] = remoteTagAssignments
          .where((ta) => ta['task_id'] == taskId)
          .map((ta) => ta['tag_id'] as String?)
          .whereType<String>()
          .toList(growable: false);
    }

    await db.applyRemoteWorkspaceContent(
      projects: projectsToApplyLocally,
      tasks: tasksToApplyLocally,
      taskAssigneesByTask: assigneesByTask,
      tags: remoteTags,
      tagIdsByTask: tagIdsByTask,
      comments: commentsToApplyLocally,
    );
  }

  static bool _isValidUuid(String? value) {
    final trimmed = value?.trim();
    return trimmed != null &&
        trimmed.isNotEmpty &&
        Uuid.isValidUUID(fromString: trimmed);
  }

  static String? _sanitizeUuid(String? value, String fallbackUuid) {
    if (_isValidUuid(value)) return value!.trim().toLowerCase();
    return _isValidUuid(fallbackUuid) ? fallbackUuid.trim().toLowerCase() : null;
  }

  static DateTime _parseUpdatedAt(Map<String, Object?> row) {
    final raw = row['updated_at'] as String?;
    return (raw == null ? null : DateTime.tryParse(raw)?.toUtc()) ??
        DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  }

  static bool _isLocalNewer(
    Map<String, Object?> local,
    Map<String, Object?> remote,
  ) => _parseUpdatedAt(local).isAfter(_parseUpdatedAt(remote));

  static bool _isRemoteNewer(
    Map<String, Object?> local,
    Map<String, Object?> remote,
  ) => _parseUpdatedAt(remote).isAfter(_parseUpdatedAt(local));

  Future<void> markNotificationRead({
    required SupabaseConfig config,
    required String notificationId,
  }) async {
    if (!config.isAuthenticated) return;
    final httpClient = client ?? http.Client();
    final shouldClose = client == null;
    try {
      await httpClient
          .patch(
            _restUri(config, 'notifications', {'id': 'eq.$notificationId'}),
            headers: _headers(config, prefer: 'return=minimal'),
            body: jsonEncode({
              'read_at': DateTime.now().toUtc().toIso8601String(),
            }),
          )
          .timeout(const Duration(seconds: 10));
    } catch (_) {
    } finally {
      if (shouldClose) httpClient.close();
    }
  }

  Future<void> markAllNotificationsRead({
    required SupabaseConfig config,
  }) async {
    if (!config.isAuthenticated) return;
    final httpClient = client ?? http.Client();
    final shouldClose = client == null;
    try {
      await httpClient
          .patch(
            _restUri(config, 'notifications', {
              'user_id': 'eq.${config.session!.userId}',
              'read_at': 'is.null',
            }),
            headers: _headers(config, prefer: 'return=minimal'),
            body: jsonEncode({
              'read_at': DateTime.now().toUtc().toIso8601String(),
            }),
          )
          .timeout(const Duration(seconds: 10));
    } catch (_) {
    } finally {
      if (shouldClose) httpClient.close();
    }
  }

  static List<Map<String, Object?>> _decodeJsonList(String body) {
    final trimmed = body.trim();
    if (trimmed.isEmpty) return const [];
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((e) => e.cast<String, Object?>())
            .toList(growable: false);
      }
    } catch (_) {}
    return const [];
  }

  static String _extractError(String body, int statusCode) {
    final trimmed = body.trim();
    if (trimmed.isNotEmpty) {
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map) {
          for (final key in ['message', 'msg', 'details', 'hint', 'error']) {
            final value = decoded[key];
            if (value is String && value.trim().isNotEmpty) {
              return value.trim();
            }
          }
        }
      } catch (_) {}
    }
    return 'Supabase request failed (HTTP $statusCode).';
  }
}

final supabaseRemoteServiceProvider = Provider<SupabaseRemoteService>(
  (ref) => SupabaseRemoteService(),
);
