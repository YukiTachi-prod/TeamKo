import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:teamko/data/local_database.dart';
import 'package:teamko/data/supabase_config.dart';
import 'package:teamko/data/supabase_remote_service.dart';

void main() {
  const testUrl = 'https://example.supabase.co';
  const testKey = 'sb_publishable_test_key';
  const ownerId = '11111111-2222-4333-8444-555555555555';
  const inviteeId = 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee';

  late LocalDatabase db;

  setUp(() async {
    db = await LocalDatabase.openInMemory();
  });

  tearDown(() async {
    await db.close();
  });

  test('inviteMemberByUuid syncs workspace, adds member, and sends notification', () async {
    final workspace = await db.createWorkspace(
      'Thesis Group A',
      kind: 'shared',
      ownerUserId: ownerId,
      ownerDisplayName: 'Yuki',
    );
    const config = SupabaseConfig(
      projectUrl: testUrl,
      publicKey: testKey,
      session: SupabaseAuthSession(
        userId: ownerId,
        email: 'yuki@example.edu',
        displayName: 'Yuki',
        accessToken: 'owner-token',
        refreshToken: 'owner-refresh',
      ),
    );

    final requests = <String>[];
    Map<String, dynamic>? sentNotification;
    final client = MockClient((request) async {
      requests.add('${request.method} ${request.url.path}');
      if (request.method == 'GET' && request.url.path == '/rest/v1/workspaces') {
        return http.Response('[]', 200);
      }
      if (request.method == 'POST' && request.url.path == '/rest/v1/workspaces') {
        return http.Response('', 201);
      }
      if (request.method == 'GET' && request.url.path == '/rest/v1/users') {
        return http.Response(
          jsonEncode([
            {'id': inviteeId, 'display_name': 'Alex Kim'},
          ]),
          200,
        );
      }
      if (request.method == 'POST' &&
          request.url.path == '/rest/v1/workspace_members') {
        return http.Response('', 201);
      }
      if (request.method == 'POST' &&
          request.url.path == '/rest/v1/notifications') {
        sentNotification = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response('', 201);
      }
      return http.Response('Not found', 404);
    });

    final service = SupabaseRemoteService(client: client);
    final displayName = await service.inviteMemberByUuid(
      config: config,
      workspace: workspace,
      userId: inviteeId,
      role: 'member',
    );

    expect(displayName, 'Alex Kim');
    expect(requests, contains('POST /rest/v1/workspaces'));
    expect(requests, contains('POST /rest/v1/workspace_members'));
    expect(requests, contains('POST /rest/v1/notifications'));
    expect(sentNotification?['kind'], 'workspace_invite');
    expect(sentNotification?['user_id'], inviteeId);
    expect(
      (sentNotification?['payload_json'] as Map)['workspace_name'],
      'Thesis Group A',
    );
  });

  test('syncOnlineWorkspacesAndNotifications pulls invited workspace and unread invite', () async {
    const remoteWsId = '99999999-8888-4777-8666-555555555555';
    const notifId = '77777777-6666-4555-8444-333333333333';
    final now = DateTime.now().toUtc().toIso8601String();

    const config = SupabaseConfig(
      projectUrl: testUrl,
      publicKey: testKey,
      session: SupabaseAuthSession(
        userId: inviteeId,
        email: 'alex@example.edu',
        displayName: 'Alex Kim',
        accessToken: 'invitee-token',
        refreshToken: 'invitee-refresh',
      ),
    );

    final client = MockClient((request) async {
      if (request.method == 'GET' && request.url.path == '/rest/v1/workspaces') {
        return http.Response(
          jsonEncode([
            {
              'id': remoteWsId,
              'name': 'Thesis Group A',
              'kind': 'shared',
              'created_at': now,
              'updated_at': now,
            },
          ]),
          200,
        );
      }
      if (request.method == 'GET' &&
          request.url.path == '/rest/v1/workspace_members') {
        return http.Response(
          jsonEncode([
            {
              'workspace_id': remoteWsId,
              'user_id': ownerId,
              'role': 'owner',
              'joined_at': now,
              'users': {'display_name': 'Yuki'},
            },
            {
              'workspace_id': remoteWsId,
              'user_id': inviteeId,
              'role': 'member',
              'joined_at': now,
              'users': {'display_name': 'Alex Kim'},
            },
          ]),
          200,
        );
      }
      if (request.method == 'GET' &&
          request.url.path == '/rest/v1/notifications') {
        return http.Response(
          jsonEncode([
            {
              'id': notifId,
              'workspace_id': remoteWsId,
              'user_id': inviteeId,
              'task_id': null,
              'kind': 'workspace_invite',
              'payload_json': {
                'workspace_name': 'Thesis Group A',
                'invited_by': 'Yuki',
                'role': 'member',
              },
              'created_at': now,
              'read_at': null,
            },
          ]),
          200,
        );
      }
      return http.Response('Not found', 404);
    });

    final service = SupabaseRemoteService(client: client);
    final summary = await service.syncOnlineWorkspacesAndNotifications(
      config: config,
      db: db,
    );

    expect(summary, isNotNull);
    expect(summary!.workspaceCount, 1);
    expect(summary.unreadCount, 1);

    final workspaces = await db.loadWorkspaces();
    expect(workspaces.any((w) => w.id == remoteWsId && w.name == 'Thesis Group A'), isTrue);

    final members = await db.loadMembers(remoteWsId);
    expect(members, hasLength(2));
    expect(members.map((m) => m.displayName), containsAll(['Yuki', 'Alex Kim']));

    final notifications = await db.loadNotifications(userId: inviteeId);
    expect(notifications, hasLength(1));
    expect(notifications.single.isRead, isFalse);
    expect(notifications.single.title, 'Added to Thesis Group A');
    expect(notifications.single.message, contains('Yuki invited you'));

    await db.markNotificationRead(notifId);
    final afterRead = await db.loadNotifications(userId: inviteeId);
    expect(afterRead.single.isRead, isTrue);
  });
}
