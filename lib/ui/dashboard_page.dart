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
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 640;
            final padding = compact
                ? const EdgeInsets.fromLTRB(20, 20, 20, 36)
                : const EdgeInsets.fromLTRB(32, 36, 32, 48);

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 840),
                child: CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: padding,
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
                              onOpenTask: (task) =>
                                  _openTask(context, ref, task),
                              onQuickNewTask: () => _openTask(context, ref),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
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
        // Editorial header
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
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
            const SizedBox(width: 16),
            FilledButton.icon(
              onPressed: onQuickNewTask,
              icon: const Icon(Icons.add_rounded, size: 17),
              label: const Text('New task'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Divider(height: 1, color: p.border),
        // Hero metric & inline completion progress (no container boxes)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const EyebrowText('ACTIVE TASKS'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 16,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.end,
                children: [
                  Text(
                    '${summary.activeTasks}',
                    style: Theme.of(context).textTheme.displayLarge,
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      '$completionPercent% complete · ${summary.completedTasks} of ${summary.totalTasks} tasks done',
                      style: TaskspaceTheme.monoStyle(
                        context,
                        fontSize: 12.5,
                        color: p.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              LinearProgressIndicator(
                value: summary.completionRate,
                minHeight: 2,
                color: p.accent,
                backgroundColor: p.border,
              ),
            ],
          ),
        ),
        Divider(height: 1, color: p.border),
        // Hairline-divided metrics strip
        LayoutBuilder(
          builder: (context, constraints) {
            final metrics = [
              _MetricColumn(
                label: 'COMPLETED',
                value: '${summary.completedTasks}',
                valueColor: p.textPrimary,
              ),
              _MetricColumn(
                label: 'OVERDUE',
                value: '${summary.overdueTasks}',
                valueColor: summary.overdueTasks > 0
                    ? p.negative
                    : p.textPrimary,
              ),
              _MetricColumn(
                label: 'ACTIVE PROJECTS',
                value: '${summary.activeProjects}',
                valueColor: p.textPrimary,
              ),
            ];

            if (constraints.maxWidth >= 480) {
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < metrics.length; i++) ...[
                      if (i > 0) VerticalDivider(width: 1, color: p.border),
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            i == 0 ? 0 : 24,
                            18,
                            20,
                            18,
                          ),
                          child: metrics[i],
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < metrics.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: p.border),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: metrics[i],
                  ),
                ],
              ],
            );
          },
        ),
        Divider(height: 1, color: p.border),
        const SizedBox(height: 36),
        // Containerless left-focused task sections
        _TaskEditorialSection(
          eyebrow: 'SCHEDULE',
          title: 'Upcoming deadlines',
          emptyMessage: 'No upcoming deadlines right now.',
          tasks: summary.upcomingTasks,
          canToggleTask: canToggleTask,
          onToggleTask: onToggleTask,
          onOpenTask: onOpenTask,
          showDueDate: true,
        ),
        const SizedBox(height: 36),
        _TaskEditorialSection(
          eyebrow: 'ACTIVITY',
          title: 'Recently updated',
          emptyMessage: 'Tasks you create or edit will appear here.',
          tasks: summary.recentlyUpdatedTasks,
          canToggleTask: canToggleTask,
          onToggleTask: onToggleTask,
          onOpenTask: onOpenTask,
          showDueDate: false,
        ),
      ],
    );
  }
}

class _MetricColumn extends StatelessWidget {
  const _MetricColumn({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        EyebrowText(label),
        const SizedBox(height: 6),
        Text(
          value,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
            color: valueColor,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _TaskEditorialSection extends StatelessWidget {
  const _TaskEditorialSection({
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        EyebrowText(eyebrow),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(width: 10),
            Text(
              '${tasks.length}',
              style: TaskspaceTheme.monoStyle(
                context,
                fontSize: 12,
                color: p.textMuted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Divider(height: 1, color: p.border),
        if (tasks.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: Text(
              emptyMessage,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: p.textMuted),
            ),
          )
        else
          for (var i = 0; i < tasks.length; i++) ...[
            if (i > 0) Divider(height: 1, color: p.border),
            _EditorialTaskRow(
              task: tasks[i],
              canToggleTask: canToggleTask,
              showDueDate: showDueDate,
              dateLabel: tasks[i].dueAt == null
                  ? null
                  : localizations.formatShortDate(tasks[i].dueAt!),
              onToggle: () => onToggleTask(tasks[i]),
              onTap: () => onOpenTask(tasks[i]),
            ),
          ],
        Divider(height: 1, color: p.border),
      ],
    );
  }
}

class _EditorialTaskRow extends StatelessWidget {
  const _EditorialTaskRow({
    required this.task,
    required this.canToggleTask,
    required this.showDueDate,
    required this.dateLabel,
    required this.onToggle,
    required this.onTap,
  });

  final TaskRecord task;
  final bool canToggleTask;
  final bool showDueDate;
  final String? dateLabel;
  final VoidCallback onToggle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final completed = task.status == 'completed';
    final subtitleParts = [
      taskStatusLabel(task.status),
      if (task.projectName != null) task.projectName!,
    ].join(' · ');

    return InkWell(
      onTap: onTap,
      hoverColor: p.subtleSurface.withValues(alpha: 0.7),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: 28,
              height: 28,
              child: IconButton(
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                tooltip: completed ? 'Mark as To Do' : 'Mark as completed',
                onPressed: canToggleTask ? onToggle : null,
                icon: Icon(
                  completed
                      ? Icons.check_circle_rounded
                      : task.status == 'in_progress'
                      ? Icons.play_circle_outline_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 18,
                  color: completed ? p.positive : p.textMuted,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: completed ? p.textMuted : p.textPrimary,
                      decoration: completed ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitleParts,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            if (showDueDate && dateLabel != null)
              Text(
                dateLabel!,
                style: TaskspaceTheme.monoStyle(
                  context,
                  fontSize: 12,
                  fontWeight: task.isOverdue
                      ? FontWeight.w600
                      : FontWeight.w400,
                  color: task.isOverdue ? p.negative : p.textSecondary,
                ),
              )
            else
              Text(
                priorityLabel(task.priority).toUpperCase(),
                style: TaskspaceTheme.eyebrowStyle(
                  context,
                  color: priorityColor(p, task.priority),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Could not open your local workspace.'),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
      ],
    ),
  );
}
