import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/local_database.dart';
import 'flat_components.dart';
import 'task_editor_dialog.dart';
import 'theme.dart';

Future<void> showTaskDetailPanel(
  BuildContext context,
  String taskId,
) async {
  final width = MediaQuery.sizeOf(context).width;
  if (width < 700) {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.92,
        child: TaskDetailPanel(taskId: taskId),
      ),
    );
    return;
  }

  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close task details',
    barrierColor: Colors.black38,
    transitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (context, _, _) => Align(
      alignment: Alignment.centerRight,
      child: Material(
        elevation: 0,
        color: context.palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.horizontal(
            left: Radius.circular(TaskspaceTheme.sheetRadius),
          ),
          side: BorderSide(color: context.palette.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: 470,
          height: double.infinity,
          child: SafeArea(child: TaskDetailPanel(taskId: taskId)),
        ),
      ),
    ),
    transitionBuilder: (context, animation, _, child) {
      final offset = Tween<Offset>(
        begin: const Offset(0.18, 0),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic));
      return SlideTransition(position: offset, child: child);
    },
  );
}

class TaskDetailPanel extends ConsumerStatefulWidget {
  const TaskDetailPanel({required this.taskId, super.key});

  final String taskId;

  @override
  ConsumerState<TaskDetailPanel> createState() => _TaskDetailPanelState();
}

class _TaskDetailPanelState extends ConsumerState<TaskDetailPanel> {
  final _subtaskController = TextEditingController();
  final _commentController = TextEditingController();
  bool _submittingSubtask = false;
  bool _submittingComment = false;

  @override
  void dispose() {
    _subtaskController.dispose();
    _commentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final taskAsync = ref.watch(taskByIdProvider(widget.taskId));
    final subtasksAsync = ref.watch(subtasksProvider(widget.taskId));
    final commentsAsync = ref.watch(taskCommentsProvider(widget.taskId));
    final activityAsync = ref.watch(taskActivityProvider(widget.taskId));
    final allTagsAsync = ref.watch(tagsProvider);
    final colors = Theme.of(context).colorScheme;

    return taskAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => Center(
        child: TextButton(
          onPressed: () => ref.invalidate(taskByIdProvider(widget.taskId)),
          child: const Text('Could not load task. Try again'),
        ),
      ),
      data: (task) {
        if (task == null) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('This task is no longer available.'),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Close'),
                ),
              ],
            ),
          );
        }

        final subtasks = subtasksAsync.asData?.value ?? const <TaskRecord>[];
        final comments =
            commentsAsync.asData?.value ?? const <TaskCommentRecord>[];
        final activity =
            activityAsync.asData?.value ?? const <ActivityLogRecord>[];
        final allTags = allTagsAsync.asData?.value ?? const <TagRecord>[];
        final completedSubtasks = subtasks
            .where((s) => s.status == 'completed')
            .length;

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      task.projectName ?? 'Task details',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Edit task',
                    onPressed: () => _openEditDialog(task),
                    icon: const Icon(Icons.edit_outlined, size: 19),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'More actions',
                    onSelected: (action) {
                      if (action == 'duplicate') _duplicateTask(task);
                      if (action == 'delete') _deleteTask(task);
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'duplicate',
                        child: Text('Duplicate task'),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text('Delete task'),
                      ),
                    ],
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
                children: [
                  Builder(
                    builder: (context) {
                      final role =
                          ref.watch(currentWorkspaceRoleProvider).asData?.value ??
                          'owner';
                      final canToggle = canToggleTaskCompletion(role);
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: task.status == 'completed'
                                ? 'Mark as To Do'
                                : 'Mark as completed',
                            onPressed: canToggle
                                ? () async {
                                    final next = task.status == 'completed'
                                        ? 'todo'
                                        : 'completed';
                                    await ref
                                        .read(localDatabaseProvider)
                                        .updateTaskStatus(task.id, next);
                                    invalidateWorkspaceData(ref);
                                  }
                                : null,
                            icon: Icon(
                              task.status == 'completed'
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              color: task.status == 'completed'
                                  ? colors.primary
                                  : colors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              task.title,
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(
                                    decoration: task.status == 'completed'
                                        ? TextDecoration.lineThrough
                                        : null,
                                  ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  if (task.description.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      task.description,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  _PropertiesCard(
                    task: task,
                    allTags: allTags,
                    onStatusChanged: (status) async {
                      await ref
                          .read(localDatabaseProvider)
                          .updateTaskStatus(task.id, status);
                      invalidateWorkspaceData(ref);
                    },
                    onPriorityChanged: (priority) async {
                      await ref
                          .read(localDatabaseProvider)
                          .updateTaskPriority(task.id, priority);
                      invalidateWorkspaceData(ref);
                    },
                    onSelectDueDate: () => _pickDueDate(task),
                    onClearDueDate: () async {
                      await ref
                          .read(localDatabaseProvider)
                          .updateTaskDueDate(task.id, null);
                      invalidateWorkspaceData(ref);
                    },
                    onToggleTag: (tag, assign) async {
                      await ref
                          .read(localDatabaseProvider)
                          .toggleTaskTag(
                            taskId: task.id,
                            tag: tag,
                            assign: assign,
                          );
                      invalidateWorkspaceData(ref);
                    },
                    onCreateTag: () => _createAndAssignTag(task),
                  ),
                  const SizedBox(height: 22),
                  // Subtasks
                  Row(
                    children: [
                      Text(
                        'Subtasks',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(width: 8),
                      if (subtasks.isNotEmpty)
                        Text(
                          '$completedSubtasks/${subtasks.length}',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: colors.onSurfaceVariant),
                        ),
                    ],
                  ),
                  if (subtasks.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: completedSubtasks / subtasks.length,
                        minHeight: 5,
                        backgroundColor: colors.surfaceContainerHighest,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  for (final sub in subtasks)
                    Row(
                      children: [
                        Checkbox(
                          visualDensity: VisualDensity.compact,
                          value: sub.status == 'completed',
                          onChanged: (_) => _toggleSubtask(sub.id),
                        ),
                        Expanded(
                          child: Text(
                            sub.title,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  decoration: sub.status == 'completed'
                                      ? TextDecoration.lineThrough
                                      : null,
                                  color: sub.status == 'completed'
                                      ? colors.onSurfaceVariant
                                      : null,
                                ),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: 'Remove subtask',
                          onPressed: () => _deleteSubtask(sub.id),
                          icon: const Icon(Icons.close_rounded, size: 16),
                        ),
                      ],
                    ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _subtaskController,
                          enabled: !_submittingSubtask,
                          decoration: const InputDecoration(
                            hintText: 'Add a subtask…',
                          ),
                          onSubmitted: (_) => _addSubtask(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.tonal(
                        onPressed: _submittingSubtask ? null : _addSubtask,
                        child: const Text('Add'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  // Comments
                  Row(
                    children: [
                      Text(
                        'Comments',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(width: 8),
                      if (comments.isNotEmpty)
                        Text(
                          '${comments.length}',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: colors.onSurfaceVariant),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (comments.isEmpty)
                    Text(
                      'No comments yet.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    )
                  else
                    for (final comment in comments) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: context.palette.subtleSurface,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                FlatIconBadge.text(
                                  label: comment.authorName.isEmpty
                                      ? '?'
                                      : comment.authorName[0].toUpperCase(),
                                  compact: true,
                                  color: context.palette.accent,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    comment.authorName,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.labelMedium,
                                  ),
                                ),
                                Text(
                                  _formatTimestamp(context, comment.createdAt),
                                  style: Theme.of(context).textTheme.labelSmall
                                      ?.copyWith(
                                        color: colors.onSurfaceVariant,
                                      ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                    minWidth: 28,
                                    minHeight: 28,
                                  ),
                                  tooltip: 'Delete comment',
                                  onPressed: () => _deleteComment(comment.id),
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 15,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              comment.body,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                    ],
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _commentController,
                          enabled: !_submittingComment,
                          minLines: 1,
                          maxLines: 4,
                          decoration: const InputDecoration(
                            hintText: 'Write a comment…',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: _submittingComment ? null : _addComment,
                        child: const Text('Post'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  // Activity History
                  Text(
                    'Activity',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 10),
                  if (activity.isEmpty)
                    Text(
                      'No activity recorded yet.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    )
                  else
                    for (final item in activity)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Icon(
                                Icons.circle,
                                size: 7,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.describe(),
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                  Text(
                                    _formatTimestamp(context, item.createdAt),
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          color: colors.onSurfaceVariant,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  String _formatTimestamp(BuildContext context, DateTime dateTime) {
    final localizations = MaterialLocalizations.of(context);
    final date = localizations.formatShortDate(dateTime);
    final time = localizations.formatTimeOfDay(
      TimeOfDay.fromDateTime(dateTime),
    );
    return '$date · $time';
  }

  Future<void> _openEditDialog(TaskRecord task) async {
    await showDialog<void>(
      context: context,
      builder: (_) => TaskEditorDialog(
        task: task,
        onSaved: () => invalidateWorkspaceData(ref),
      ),
    );
  }

  Future<void> _pickDueDate(TaskRecord task) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: task.dueAt ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 10),
    );
    if (picked == null) return;
    await ref.read(localDatabaseProvider).updateTaskDueDate(task.id, picked);
    invalidateWorkspaceData(ref);
  }

  Future<void> _createAndAssignTag(TaskRecord task) async {
    final controller = TextEditingController();
    final name = await showDialog<String?>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New tag'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 40,
          decoration: const InputDecoration(
            labelText: 'Tag name',
            hintText: 'e.g. urgent-fix, thesis',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (v) => Navigator.of(context).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.trim().isEmpty) return;
    final existingCount = (ref.read(tagsProvider).asData?.value ?? const [])
        .length;
    final color = kTagColorHexes[existingCount % kTagColorHexes.length];
    final db = ref.read(localDatabaseProvider);
    final tag = await db.createTag(
      workspaceId: task.workspaceId,
      name: name,
      color: color,
    );
    await db.toggleTaskTag(taskId: task.id, tag: tag, assign: true);
    invalidateWorkspaceData(ref);
  }

  Future<void> _addSubtask() async {
    final title = _subtaskController.text.trim();
    if (title.isEmpty) return;
    setState(() => _submittingSubtask = true);
    try {
      await ref
          .read(localDatabaseProvider)
          .createSubtask(parentTaskId: widget.taskId, title: title);
      _subtaskController.clear();
      invalidateWorkspaceData(ref);
    } finally {
      if (mounted) setState(() => _submittingSubtask = false);
    }
  }

  Future<void> _toggleSubtask(String subtaskId) async {
    await ref.read(localDatabaseProvider).toggleSubtask(subtaskId);
    invalidateWorkspaceData(ref);
  }

  Future<void> _deleteSubtask(String subtaskId) async {
    await ref.read(localDatabaseProvider).deleteSubtask(subtaskId);
    invalidateWorkspaceData(ref);
  }

  Future<void> _addComment() async {
    final body = _commentController.text.trim();
    if (body.isEmpty) return;
    setState(() => _submittingComment = true);
    try {
      await ref
          .read(localDatabaseProvider)
          .addTaskComment(taskId: widget.taskId, body: body);
      _commentController.clear();
      invalidateWorkspaceData(ref);
    } finally {
      if (mounted) setState(() => _submittingComment = false);
    }
  }

  Future<void> _deleteComment(String commentId) async {
    await ref.read(localDatabaseProvider).deleteTaskComment(commentId);
    invalidateWorkspaceData(ref);
  }

  Future<void> _duplicateTask(TaskRecord task) async {
    await ref.read(localDatabaseProvider).duplicateTask(task.id);
    invalidateWorkspaceData(ref);
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Task duplicated.')));
    }
  }

  Future<void> _deleteTask(TaskRecord task) async {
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
    if (confirmed != true || !mounted) return;
    await ref.read(localDatabaseProvider).deleteTask(task.id);
    invalidateWorkspaceData(ref);
    if (mounted) Navigator.of(context).pop();
  }
}

class _PropertiesCard extends StatelessWidget {
  const _PropertiesCard({
    required this.task,
    required this.allTags,
    required this.onStatusChanged,
    required this.onPriorityChanged,
    required this.onSelectDueDate,
    required this.onClearDueDate,
    required this.onToggleTag,
    required this.onCreateTag,
  });

  final TaskRecord task;
  final List<TagRecord> allTags;
  final ValueChanged<String> onStatusChanged;
  final ValueChanged<String> onPriorityChanged;
  final VoidCallback onSelectDueDate;
  final VoidCallback onClearDueDate;
  final void Function(TagRecord tag, bool assign) onToggleTag;
  final VoidCallback onCreateTag;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final assignedTagIds = task.tags.map((t) => t.id).toSet();

    return FlatCard(
      padding: const EdgeInsets.all(14),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _PropertyRow(
              label: 'Status',
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  isDense: true,
                  value: task.status,
                  items: kTaskStatuses
                      .map(
                        (s) => DropdownMenuItem(
                          value: s,
                          child: Text(taskStatusLabel(s)),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) onStatusChanged(v);
                  },
                ),
              ),
            ),
            const Divider(height: 16),
            _PropertyRow(
              label: 'Priority',
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  isDense: true,
                  value: task.priority,
                  items: kPriorities
                      .map(
                        (p) => DropdownMenuItem(
                          value: p,
                          child: Text(priorityLabel(p)),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) onPriorityChanged(v);
                  },
                ),
              ),
            ),
            const Divider(height: 16),
            _PropertyRow(
              label: 'Due date',
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: onSelectDueDate,
                    icon: const Icon(Icons.calendar_today_outlined, size: 15),
                    label: Text(
                      task.dueAt == null
                          ? 'Set due date'
                          : MaterialLocalizations.of(
                              context,
                            ).formatMediumDate(task.dueAt!),
                      style: task.isOverdue
                          ? TextStyle(
                              color: colors.error,
                              fontWeight: FontWeight.w600,
                            )
                          : null,
                    ),
                  ),
                  if (task.dueAt != null)
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Clear due date',
                      onPressed: onClearDueDate,
                      icon: const Icon(Icons.close_rounded, size: 15),
                    ),
                ],
              ),
            ),
            const Divider(height: 16),
            _PropertyRow(
              label: 'Assignees',
              child: Text(
                task.assigneeNames.isEmpty
                    ? 'Unassigned'
                    : task.assigneeNames.join(', '),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            const Divider(height: 16),
            Row(
              children: [
                Text(
                  'Tags',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: onCreateTag,
                  icon: const Icon(Icons.add_rounded, size: 15),
                  label: const Text('Tag'),
                ),
              ],
            ),
            if (allTags.isNotEmpty)
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: allTags.map((tag) {
                  final selected = assignedTagIds.contains(tag.id);
                  return FilterChip(
                    visualDensity: VisualDensity.compact,
                    selected: selected,
                    label: Text('#${tag.name}'),
                    onSelected: (v) => onToggleTag(tag, v),
                  );
                }).toList(),
              ),
          ],
        ),
      );
  }
}

class _PropertyRow extends StatelessWidget {
  const _PropertyRow({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 86,
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        Expanded(
          child: Align(alignment: Alignment.centerLeft, child: child),
        ),
      ],
    );
  }
}
