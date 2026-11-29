import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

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
