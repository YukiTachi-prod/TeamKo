import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/local_database.dart';
import 'flat_components.dart';
import 'task_detail_panel.dart';
import 'task_editor_dialog.dart';
import 'theme.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(dashboardSummaryProvider);
    final role = ref.watch(currentWorkspaceRoleProvider).asData?.value ?? 'owner';
    final canToggle = canToggleTaskCompletion(role);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: TaskspaceTheme.maxContainerWidth,
            ),
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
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
                          canToggleTask: canToggle,
                          onToggleTask: (task) => _toggleTask(ref, task),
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

  Future<void> _toggleTask(WidgetRef ref, TaskRecord task) async {
    final next = task.status == 'completed' ? 'todo' : 'completed';
    await ref.read(localDatabaseProvider).updateTaskStatus(task.id, next);
    invalidateWorkspaceData(ref);
  }

  Future<void> _openTask(
    BuildContext context,
    WidgetRef ref, [
    TaskRecord? task,
  ]) async {
    if (task != null) {
      await showTaskDetailPanel(context, task.id);
      return;
    }
    await showTaskEditorSheet(
      context,
      onSaved: () => invalidateWorkspaceData(ref),
    );
  }
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({
    required this.summary,
    required this.canToggleTask,
    required this.onToggleTask,
    required this.onOpenTask,
    required this.onQuickNewTask,
  });

  final DashboardSummary summary;
  final bool canToggleTask;
  final ValueChanged<TaskRecord> onToggleTask;
  final ValueChanged<TaskRecord> onOpenTask;
  final VoidCallback onQuickNewTask;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final completionPercent = (summary.completionRate * 100).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  EyebrowText(summary.workspaceName),
                  const SizedBox(height: 6),
                  Text(
                    'Overview',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ],
              ),
            ),
            FilledButton.icon(
              onPressed: onQuickNewTask,
              icon: const Icon(Icons.add_rounded, size: 17),
              label: const Text('New task'),
            ),
          ],
        ),
        const SizedBox(height: 20),
        // Bento 1px hairline border grid per theme.md Section 4
        FlatCard(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const EyebrowText('ACTIVE TASKS'),
                              const SizedBox(height: 8),
                              Text(
                                '${summary.activeTasks}',
                                style: Theme.of(context).textTheme.displayLarge,
                              ),
                            ],
                          ),
                        ),
                        FlatPill(
                          label: '$completionPercent% complete',
                          tone: completionPercent == 100
                              ? p.successTone
                              : p.neutralTone,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(
                        value: summary.completionRate,
                        minHeight: 5,
                        color: p.accent,
                        backgroundColor: p.subtleSurface,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${summary.completedTasks} of ${summary.totalTasks} tasks completed in this workspace',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: p.border),
              LayoutBuilder(
                builder: (context, constraints) {
                  final cells = [
                    _MetricCell(
                      label: 'COMPLETED',
                      value: summary.completedTasks,
                      icon: Icons.check_circle_outline_rounded,
                      valueColor: p.textPrimary,
                    ),
                    _MetricCell(
                      label: 'OVERDUE',
                      value: summary.overdueTasks,
                      icon: Icons.schedule_rounded,
                      valueColor: summary.overdueTasks > 0
                          ? p.negative
                          : p.textPrimary,
                    ),
                    _MetricCell(
                      label: 'ACTIVE PROJECTS',
                      value: summary.activeProjects,
                      icon: Icons.folder_outlined,
                      valueColor: p.textPrimary,
                    ),
                  ];

                  if (constraints.maxWidth >= 600) {
                    return IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 0; i < cells.length; i++) ...[
                            if (i > 0) VerticalDivider(width: 1, color: p.border),
                            Expanded(child: cells[i]),
                          ],
                        ],
                      ),
                    );
                  }
                  return Column(
                    children: [
                      for (var i = 0; i < cells.length; i++) ...[
                        if (i > 0) Divider(height: 1, color: p.border),
                        cells[i],
                      ],
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) {
            final sideBySide = constraints.maxWidth >= 780;
            final upcoming = _TaskSectionCard(
              eyebrow: 'SCHEDULE',
              title: 'Upcoming deadlines',
              emptyMessage: 'No upcoming deadlines right now.',
              tasks: summary.upcomingTasks,
              canToggleTask: canToggleTask,
              onToggleTask: onToggleTask,
              onOpenTask: onOpenTask,
              showDueDate: true,
            );
            final recent = _TaskSectionCard(
              eyebrow: 'ACTIVITY',
              title: 'Recently updated',
              emptyMessage: 'Tasks you create or edit will appear here.',
              tasks: summary.recentlyUpdatedTasks,
              canToggleTask: canToggleTask,
              onToggleTask: onToggleTask,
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

class _MetricCell extends StatelessWidget {
  const _MetricCell({
    required this.label,
    required this.value,
    required this.icon,
    required this.valueColor,
  });

  final String label;
  final int value;
  final IconData icon;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      child: Row(
        children: [
          FlatIconBadge(icon: icon, compact: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                EyebrowText(label),
                const SizedBox(height: 4),
                Text(
                  '$value',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: valueColor,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.arrow_outward_rounded, size: 14, color: p.borderStrong),
        ],
      ),
    );
  }
}

class _TaskSectionCard extends StatelessWidget {
  const _TaskSectionCard({
    required this.eyebrow,
    required this.title,
    required this.emptyMessage,
    required this.tasks,
    required this.canToggleTask,
    required this.onToggleTask,
    required this.onOpenTask,
    required this.showDueDate,
  });

  final String eyebrow;
  final String title;
  final String emptyMessage;
  final List<TaskRecord> tasks;
  final bool canToggleTask;
  final ValueChanged<TaskRecord> onToggleTask;
  final ValueChanged<TaskRecord> onOpenTask;
  final bool showDueDate;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final localizations = MaterialLocalizations.of(context);

    return FlatCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
            child: FlatSectionHeader(eyebrow: eyebrow, title: title),
          ),
          Divider(height: 1, color: p.border),
          if (tasks.isEmpty)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                emptyMessage,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            )
          else
            for (var i = 0; i < tasks.length; i++) ...[
              if (i > 0) Divider(height: 1, color: p.border),
              InkWell(
                onTap: () => onOpenTask(tasks[i]),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: tasks[i].status == 'completed'
                            ? 'Mark as To Do'
                            : 'Mark as completed',
                        onPressed: canToggleTask
                            ? () => onToggleTask(tasks[i])
                            : null,
                        icon: Icon(
                          tasks[i].status == 'completed'
                              ? Icons.check_circle_rounded
                              : tasks[i].status == 'in_progress'
                              ? Icons.play_circle_outline_rounded
                              : Icons.radio_button_unchecked_rounded,
                          size: 19,
                          color: tasks[i].status == 'completed'
                              ? p.positive
                              : p.textMuted,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tasks[i].title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w500,
                                    decoration: tasks[i].status == 'completed'
                                        ? TextDecoration.lineThrough
                                        : null,
                                  ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              [
                                taskStatusLabel(tasks[i].status),
                                if (tasks[i].projectName != null)
                                  tasks[i].projectName!,
                              ].join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      if (showDueDate && tasks[i].dueAt != null)
                        FlatPill(
                          label: localizations.formatShortDate(tasks[i].dueAt!),
                          tone: tasks[i].isOverdue
                              ? p.errorTone
                              : p.neutralTone,
                        )
                      else
                        FlatPill(
                          label: priorityLabel(tasks[i].priority),
                          tone: priorityTone(p, tasks[i].priority),
                        ),
                    ],
                  ),
                ),
              ),
            ],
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
