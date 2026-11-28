import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/local_database.dart';
import 'task_editor_dialog.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(dashboardSummaryProvider);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1180),
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(34, 34, 34, 32),
                  sliver: SliverList.list(
                    children: [
                      summary.when(
                        loading: () => const LinearProgressIndicator(),
                        error: (error, stack) => _LoadError(
                          onRetry: () =>
                              ref.invalidate(dashboardSummaryProvider),
                        ),
                        data: (data) => _DashboardContent(
                          summary: data,
                          onOpenTask: (task) => _openTask(context, ref, task),
                          onQuickNewTask: () => _openTask(context, ref),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openTask(
    BuildContext context,
    WidgetRef ref, [
    TaskRecord? task,
  ]) async {
    await showDialog<void>(
      context: context,
      builder: (_) => TaskEditorDialog(
        task: task,
        onSaved: () => invalidateWorkspaceData(ref),
      ),
    );
  }
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({
    required this.summary,
    required this.onOpenTask,
    required this.onQuickNewTask,
  });

  final DashboardSummary summary;
  final ValueChanged<TaskRecord> onOpenTask;
  final VoidCallback onQuickNewTask;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final completionPercent = (summary.completionRate * 100).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    summary.workspaceName,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Good to see you',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'A clear view of what needs your attention.',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            FilledButton.icon(
              onPressed: onQuickNewTask,
              icon: const Icon(Icons.add_rounded),
              label: const Text('New task'),
            ),
          ],
        ),
        const SizedBox(height: 28),
        _SummaryGrid(
          activeTasks: summary.activeTasks,
          completedTasks: summary.completedTasks,
          overdueTasks: summary.overdueTasks,
          activeProjects: summary.activeProjects,
        ),
        const SizedBox(height: 24),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Completion progress',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const Spacer(),
                    Text(
                      '${summary.completedTasks} of ${summary.totalTasks} tasks ($completionPercent%)',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: summary.completionRate,
                    minHeight: 8,
                    backgroundColor: colors.surfaceContainerHighest,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        LayoutBuilder(
          builder: (context, constraints) {
            final sideBySide = constraints.maxWidth >= 780;
            final upcoming = _TaskSectionCard(
              title: 'Upcoming deadlines',
              emptyMessage: 'No upcoming deadlines right now.',
              tasks: summary.upcomingTasks,
              onOpenTask: onOpenTask,
              showDueDate: true,
            );
            final recent = _TaskSectionCard(
              title: 'Recently updated',
              emptyMessage: 'Tasks you create or edit will appear here.',
              tasks: summary.recentlyUpdatedTasks,
              onOpenTask: onOpenTask,
              showDueDate: false,
            );

            if (sideBySide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: upcoming),
                  const SizedBox(width: 16),
                  Expanded(child: recent),
                ],
              );
            }
            return Column(
              children: [
                upcoming,
                const SizedBox(height: 16),
                recent,
              ],
            );
          },
        ),
      ],
    );
  }
}

class _TaskSectionCard extends StatelessWidget {
  const _TaskSectionCard({
    required this.title,
    required this.emptyMessage,
    required this.tasks,
    required this.onOpenTask,
    required this.showDueDate,
  });

  final String title;
  final String emptyMessage;
  final List<TaskRecord> tasks;
  final ValueChanged<TaskRecord> onOpenTask;
  final bool showDueDate;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final localizations = MaterialLocalizations.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            if (tasks.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  emptyMessage,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              )
            else
              for (var i = 0; i < tasks.length; i++) ...[
                if (i > 0) Divider(height: 1, color: Theme.of(context).dividerColor),
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  onTap: () => onOpenTask(tasks[i]),
                  title: Text(
                    tasks[i].title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      decoration: tasks[i].status == 'completed'
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                  subtitle: Text(
                    [
                      taskStatusLabel(tasks[i].status),
                      if (tasks[i].projectName != null) tasks[i].projectName!,
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: showDueDate && tasks[i].dueAt != null
                      ? Text(
                          localizations.formatShortDate(tasks[i].dueAt!),
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: tasks[i].isOverdue
                                    ? colors.error
                                    : colors.onSurfaceVariant,
                                fontWeight: tasks[i].isOverdue
                                    ? FontWeight.w600
                                    : null,
                              ),
                        )
                      : Text(
                          priorityLabel(tasks[i].priority),
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(color: colors.onSurfaceVariant),
                        ),
                ),
              ],
          ],
        ),
      ),
    );
  }
}

class _SummaryGrid extends StatelessWidget {
  const _SummaryGrid({
    required this.activeTasks,
    required this.completedTasks,
    required this.overdueTasks,
    required this.activeProjects,
  });

  final int activeTasks;
  final int completedTasks;
  final int overdueTasks;
  final int activeProjects;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      height: 184,
      child: Column(
        children: [
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: _SummaryCell(
                    label: 'Active tasks',
                    value: activeTasks,
                  ),
                ),
                VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: colors.outlineVariant,
                ),
                Expanded(
                  child: _SummaryCell(
                    label: 'Completed',
                    value: completedTasks,
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, thickness: 1, color: colors.outlineVariant),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: _SummaryCell(label: 'Overdue', value: overdueTasks),
                ),
                VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: colors.outlineVariant,
                ),
                Expanded(
                  child: _SummaryCell(
                    label: 'Active projects',
                    value: activeProjects,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryCell extends StatelessWidget {
  const _SummaryCell({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 7),
          Text('$value', style: Theme.of(context).textTheme.headlineMedium),
        ],
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      children: [
        const Text('Could not open your local workspace.'),
        TextButton(onPressed: onRetry, child: const Text('Try again')),
      ],
    ),
  );
}
