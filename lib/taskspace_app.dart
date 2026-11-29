import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'ui/app_shell.dart';
import 'ui/calendar_page.dart';
import 'ui/dashboard_page.dart';
import 'ui/members_page.dart';
import 'ui/project_detail_page.dart';
import 'ui/projects_page.dart';
import 'ui/task_list_page.dart';
import 'ui/theme.dart';

final _router = GoRouter(
  initialLocation: '/',
  routes: [
    ShellRoute(
      builder: (context, state, child) => AppShell(child: child),
      routes: [
        GoRoute(path: '/', builder: (context, state) => const DashboardPage()),
        GoRoute(
          path: '/my-tasks',
          builder: (context, state) => const TaskListPage(assignedToMe: true),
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

class TaskspaceApp extends ConsumerWidget {
  const TaskspaceApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appearance = ref.watch(appearanceProvider);
    return MaterialApp.router(
      title: 'TeamKo',
      debugShowCheckedModeBanner: false,
      theme: TaskspaceTheme.light(customAccent: appearance.customAccent),
      darkTheme: TaskspaceTheme.dark(customAccent: appearance.customAccent),
      themeMode: appearance.themeMode,
      routerConfig: _router,
    );
  }
}
