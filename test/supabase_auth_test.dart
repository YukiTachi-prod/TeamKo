import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:teamko/data/supabase_config.dart';

void main() {
  const testUrl = 'https://example.supabase.co';
  const testKey = 'sb_publishable_test_key';
  const supabaseUserId = '11111111-2222-4333-8444-555555555555';

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('signUp persists Supabase auth.users.id UUID when session returned', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/auth/v1/signup');
      expect(
        request.url.queryParameters['redirect_to'],
        'https://teamko.vercel.app/',
      );
      expect(request.headers['apikey'], testKey);
      return http.Response(
        jsonEncode({
          'access_token': 'access-123',
          'refresh_token': 'refresh-456',
          'expires_in': 3600,
          'user': {
            'id': supabaseUserId,
            'email': 'student@example.edu',
            'user_metadata': {'display_name': 'Yuki'},
          },
        }),
        200,
      );
    });

    final service = SupabaseAuthService(client: client);
    final result = await service.signUp(
      projectUrl: testUrl,
      publicKey: testKey,
      email: 'student@example.edu',
      password: 'password123',
      displayName: 'Yuki',
    );

    expect(result.requiresEmailConfirmation, isFalse);
    expect(result.session, isNotNull);
    expect(result.session!.userId, supabaseUserId);
    expect(result.session!.displayName, 'Yuki');

    final prefs = await SharedPreferences.getInstance();
    final loaded = SupabaseAuthService.loadSession(prefs);
    expect(loaded?.userId, supabaseUserId);
  });

  test('signUp requiring email confirmation does not fabricate a local UUID', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/auth/v1/signup');
      expect(
        request.url.queryParameters['redirect_to'],
        'https://teamko.vercel.app/',
      );
      return http.Response(
        jsonEncode({
          'id': supabaseUserId,
          'email': 'student@example.edu',
        }),
        200,
      );
    });

    final service = SupabaseAuthService(client: client);
    final result = await service.signUp(
      projectUrl: testUrl,
      publicKey: testKey,
      email: 'student@example.edu',
      password: 'password123',
    );

    expect(result.requiresEmailConfirmation, isTrue);
    expect(result.session, isNull);

    final prefs = await SharedPreferences.getInstance();
    expect(SupabaseAuthService.loadSession(prefs), isNull);
  });

  test('signIn and signOut manage persisted Supabase session and UUID', () async {
    final client = MockClient((request) async {
      if (request.url.path == '/auth/v1/token') {
        expect(request.url.queryParameters['grant_type'], 'password');
        return http.Response(
          jsonEncode({
            'access_token': 'access-xyz',
            'refresh_token': 'refresh-xyz',
            'expires_in': 3600,
            'user': {
              'id': supabaseUserId,
              'email': 'student@example.edu',
              'user_metadata': {'display_name': 'Yuki'},
            },
          }),
          200,
        );
      }
      if (request.url.path == '/auth/v1/logout') {
        expect(request.headers['Authorization'], 'Bearer access-xyz');
        return http.Response('', 204);
      }
      return http.Response('Not found', 404);
    });

    final service = SupabaseAuthService(client: client);
    final session = await service.signIn(
      projectUrl: testUrl,
      publicKey: testKey,
      email: 'student@example.edu',
      password: 'password123',
    );
    expect(session.userId, supabaseUserId);

    final config = SupabaseConfig(
      projectUrl: testUrl,
      publicKey: testKey,
      session: session,
    );
    expect(config.isAuthenticated, isTrue);
    expect(config.userUuid, supabaseUserId);

    await service.signOut(
      projectUrl: testUrl,
      publicKey: testKey,
      accessToken: session.accessToken,
    );

    final prefs = await SharedPreferences.getInstance();
    expect(SupabaseAuthService.loadSession(prefs), isNull);
  });
}
