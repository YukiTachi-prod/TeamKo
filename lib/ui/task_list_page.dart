import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/local_database.dart';
import 'task_editor_dialog.dart';

class TaskListPage extends ConsumerWidget {
  const TaskListPage({required this.assignedToMe, super.key});

  final bool assignedToMe;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(taskListProvider(assignedToMe));
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1050),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 30, 28, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              assignedToMe ? 'My tasks' : 'All tasks',
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                            const SizedBox(height: 5),
                            Text(
                              assignedToMe
                                  ? 'Work assigned to you in this workspace.'
                                  : 'Plan, prioritize, and keep your work moving.',
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                                  ),
                            ),
                          ],
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: () => _openEditor(context, ref),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('New task'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Expanded(
                    child: tasks.when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (error, stack) => Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'Could not load tasks from this device.',
                            ),
                            TextButton(
                              onPressed: () => ref.invalidate(
                                taskListProvider(assignedToMe),
                              ),
                              child: const Text('Try again'),
                            ),
                          ],
                        ),
                      ),
                      data: (items) => items.isEmpty
                          ? const _EmptyTasks()
                          : ListView.separated(
                              itemCount: items.length,
                              separatorBuilder: (context, index) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (context, index) => _TaskTile(
                                task: items[index],
                                onEdit: () =>
                                    _openEditor(context, ref, items[index]),
                                onDelete: () =>
                                    _deleteTask(context, ref, items[index]),
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openEditor(
    BuildContext context,
    WidgetRef ref, [
    TaskRecord? task,
  ]) async {
    await showDialog<void>(
      context: context,
      builder: (context) => TaskEditorDialog(
        task: task,
        onSaved: () {
          ref.invalidate(taskListProvider(assignedToMe));
          ref.invalidate(taskListProvider(!assignedToMe));
          ref.invalidate(dashboardSummaryProvider);
        },
      ),
    );
  }

  Future<void> _deleteTask(
    BuildContext context,
    WidgetRef ref,
    TaskRecord task,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this task?'),
        content: Text('“${task.title}” will be removed from your lists.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await ref.read(localDatabaseProvider).deleteTask(task.id);
    ref.invalidate(taskListProvider(assignedToMe));
    ref.invalidate(taskListProvider(!assignedToMe));
    ref.invalidate(dashboardSummaryProvider);
  }
}

class _TaskTile extends StatelessWidget {
  const _TaskTile({
    required this.task,
    required this.onEdit,
    required this.onDelete,
  });

  final TaskRecord task;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: ListTile(
        onTap: onEdit,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        leading: Icon(
          task.status == 'completed'
              ? Icons.check_circle_rounded
              : task.status == 'in_progress'
              ? Icons.play_circle_outline_rounded
              : Icons.radio_button_unchecked_rounded,
          color: task.status == 'completed'
              ? colors.primary
              : colors.onSurfaceVariant,
        ),
        title: Text(
          task.title,
          style: TextStyle(
            decoration: task.status == 'completed'
                ? TextDecoration.lineThrough
                : null,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (task.description.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                task.description,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            const SizedBox(height: 7),
            Wrap(
              spacing: 7,
              runSpacing: 5,
              children: [
                _MetadataPill(label: _statusLabel(task.status)),
                _MetadataPill(
                  label: '${_priorityLabel(task.priority)} priority',
                ),
                if (task.dueAt != null)
                  _MetadataPill(
                    label:
                        'Due ${MaterialLocalizations.of(context).formatMediumDate(task.dueAt!)}',
                  ),
              ],
            ),
          ],
        ),
        trailing: PopupMenuButton<String>(
          tooltip: 'Task actions',
          onSelected: (action) => action == 'edit' ? onEdit() : onDelete(),
          itemBuilder: (context) => const [
            PopupMenuItem(value: 'edit', child: Text('Edit task')),
            PopupMenuItem(value: 'delete', child: Text('Delete task')),
          ],
        ),
      ),
    );
  }
}

class _MetadataPill extends StatelessWidget {
  const _MetadataPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(label, style: Theme.of(context).textTheme.labelSmall),
  );
}

class _EmptyTasks extends StatelessWidget {
  const _EmptyTasks();

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.inbox_outlined,
          size: 38,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(height: 12),
        Text('No tasks yet', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 6),
        const Text(
          'Add a task to get your work out of your head and into the plan.',
        ),
      ],
    ),
  );
}

String _statusLabel(String status) => switch (status) {
  'todo' => 'To Do',
  'in_progress' => 'In Progress',
  'in_review' => 'In Review',
  'completed' => 'Completed',
  _ => 'Backlog',
};

String _priorityLabel(String priority) => switch (priority) {
  'low' => 'Low',
  'high' => 'High',
  'urgent' => 'Urgent',
  _ => 'Normal',
};
