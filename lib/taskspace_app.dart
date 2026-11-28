import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'ui/app_shell.dart';
import 'ui/dashboard_page.dart';
import 'ui/placeholder_page.dart';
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
          builder: (context, state) => const PlaceholderPage(
            title: 'Projects',
            description: 'Create a project to organize related work.',
            icon: Icons.folder_open_rounded,
          ),
        ),
        GoRoute(
          path: '/calendar',
          builder: (context, state) => const PlaceholderPage(
            title: 'Calendar',
            description: 'Your task deadlines will appear on a calendar.',
            icon: Icons.calendar_month_rounded,
          ),
        ),
        GoRoute(
          path: '/members',
          builder: (context, state) => const PlaceholderPage(
            title: 'Members',
            description: 'Workspace members and local collaborators.',
            icon: Icons.group_outlined,
          ),
        ),
      ],
    ),
  ],
);

class TaskspaceApp extends ConsumerWidget {
  const TaskspaceApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
    title: 'TasKo',
    debugShowCheckedModeBanner: false,
    theme: TaskspaceTheme.light,
    darkTheme: TaskspaceTheme.dark,
    themeMode: ThemeMode.system,
    routerConfig: _router,
  );
}
