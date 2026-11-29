import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'data/supabase_config.dart';
import 'ui/app_shell.dart';
import 'ui/calendar_page.dart';
import 'ui/dashboard_page.dart';
import 'ui/login_page.dart';
import 'ui/members_page.dart';
import 'ui/project_detail_page.dart';
import 'ui/projects_page.dart';
import 'ui/task_list_page.dart';
import 'ui/theme.dart';

class _AuthRouterRefresh extends ChangeNotifier {
  void refresh() => notifyListeners();
}

class TaskspaceApp extends ConsumerStatefulWidget {
  const TaskspaceApp({super.key});

  @override
  ConsumerState<TaskspaceApp> createState() => _TaskspaceAppState();
}

class _TaskspaceAppState extends ConsumerState<TaskspaceApp> {
  late final _AuthRouterRefresh _refreshListenable;
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _refreshListenable = _AuthRouterRefresh();
    _router = GoRouter(
      initialLocation: '/',
      refreshListenable: _refreshListenable,
      redirect: (context, state) {
        final configAsync = ref.read(supabaseConfigProvider);
        if (!configAsync.hasValue && configAsync.isLoading) {
          return null;
        }
        final canEnter = configAsync.asData?.value.canEnterApp ?? false;
        final onLogin = state.matchedLocation == '/login';
        if (!canEnter && !onLogin) return '/login';
        if (canEnter && onLogin) return '/';
        return null;
      },
      routes: [
        GoRoute(
          path: '/login',
          builder: (context, state) => const LoginPage(),
        ),
        ShellRoute(
          builder: (context, state, child) => AppShell(child: child),
          routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => const DashboardPage(),
            ),
            GoRoute(
              path: '/my-tasks',
              builder: (context, state) =>
                  const TaskListPage(assignedToMe: true),
            ),
            GoRoute(
              path: '/projects',
              builder: (context, state) => const ProjectsPage(),
            ),
            GoRoute(
              path: '/projects/:projectId',
              builder: (context, state) => ProjectDetailPage(
                projectId: state.pathParameters['projectId']!,
              ),
            ),
            GoRoute(
              path: '/calendar',
              builder: (context, state) => const CalendarPage(),
            ),
            GoRoute(
              path: '/members',
              builder: (context, state) => const MembersPage(),
            ),
          ],
        ),
      ],
    );
  }

  @override
  void dispose() {
    _router.dispose();
    _refreshListenable.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appearance = ref.watch(appearanceProvider);
    final configAsync = ref.watch(supabaseConfigProvider);

    ref.listen<AsyncValue<SupabaseConfig>>(supabaseConfigProvider, (_, _) {
      _refreshListenable.refresh();
    });

    final lightTheme = TaskspaceTheme.light(
      customAccent: appearance.customAccent,
    );
    final darkTheme = TaskspaceTheme.dark(
      customAccent: appearance.customAccent,
    );

    if (!configAsync.hasValue && configAsync.isLoading) {
      return MaterialApp(
        title: 'TeamKo',
        debugShowCheckedModeBanner: false,
        theme: lightTheme,
        darkTheme: darkTheme,
        themeMode: appearance.themeMode,
        home: Builder(
          builder: (context) => Scaffold(
            backgroundColor: context.palette.background,
            body: const Center(child: CircularProgressIndicator()),
          ),
        ),
      );
    }

    return MaterialApp.router(
      title: 'TeamKo',
      debugShowCheckedModeBanner: false,
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: appearance.themeMode,
      routerConfig: _router,
    );
  }
}
