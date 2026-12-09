import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:teamko/data/local_database.dart';
import 'package:teamko/data/supabase_config.dart';
import 'package:teamko/data/supabase_remote_service.dart';
import 'package:teamko/taskspace_app.dart';
import 'package:teamko/ui/dashboard_page.dart';
import 'package:teamko/ui/login_page.dart';

class _NoOpRemoteService extends SupabaseRemoteService {
  @override
  Future<SupabaseSyncSummary?> syncOnlineWorkspacesAndNotifications({
    required SupabaseConfig config,
    required LocalDatabase db,
  }) async {
    return null;
  }
}

void main() {
  const supabaseUserId = '11111111-2222-4333-8444-555555555555';

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'skips sign-in and enters anonymously in debug mode',
    (tester) async {
      final db = await tester.runAsync(() => LocalDatabase.openInMemory());
      addTearDown(() => tester.runAsync(() => db!.close()));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [localDatabaseProvider.overrideWithValue(db!)],
          child: const TaskspaceApp(),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();

      expect(find.byType(LoginPage), findsNothing);
      expect(find.byType(DashboardPage), findsOneWidget);
    },
  );

  testWidgets(
    'starts on email/password LoginPage without manual Supabase fields or offline mode on non-mobile',
    (tester) async {
      final db = await tester.runAsync(() => LocalDatabase.openInMemory());
      addTearDown(() => tester.runAsync(() => db!.close()));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localDatabaseProvider.overrideWithValue(db!),
            debugAnonymousAuthProvider.overrideWithValue(false),
          ],
          child: const TaskspaceApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.text('Email'), findsOneWidget);
      expect(find.text('Password'), findsOneWidget);
      expect(find.text('Supabase project URL'), findsNothing);
      expect(find.text('Public client key'), findsNothing);
      expect(find.text('Use Offline mode'), findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.linux),
  );

  testWidgets(
    'shows Use Offline mode on mobile and enters app when tapped',
    (tester) async {
      final db = await tester.runAsync(() => LocalDatabase.openInMemory());
      addTearDown(() => tester.runAsync(() => db!.close()));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localDatabaseProvider.overrideWithValue(db!),
            debugAnonymousAuthProvider.overrideWithValue(false),
          ],
          child: const TaskspaceApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.text('Use Offline mode'), findsOneWidget);

      await tester.tap(find.text('Use Offline mode'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();

      expect(find.byType(LoginPage), findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'signing in authenticates directly against the configured Supabase env and opens the app',
    (tester) async {
      final db = await tester.runAsync(() => LocalDatabase.openInMemory());
      addTearDown(() => tester.runAsync(() => db!.close()));

      final mockClient = MockClient((request) async {
        expect(request.url.path, '/auth/v1/token');
        expect(request.url.host, Uri.parse(kSupabaseUrl).host);
        expect(request.headers['apikey'], kSupabasePublicKey);
        return http.Response(
          jsonEncode({
            'access_token': 'access-token-123',
            'refresh_token': 'refresh-token-123',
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

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localDatabaseProvider.overrideWithValue(db!),
            debugAnonymousAuthProvider.overrideWithValue(false),
            supabaseAuthServiceProvider.overrideWithValue(
              SupabaseAuthService(client: mockClient),
            ),
            supabaseRemoteServiceProvider.overrideWithValue(
              _NoOpRemoteService(),
            ),
          ],
          child: const TaskspaceApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Email'),
        'student@example.edu',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Password'),
        'password123',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));

      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();

      expect(find.byType(LoginPage), findsNothing);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(kSupabaseAuthUserIdKey), supabaseUserId);
    },
  );
}
