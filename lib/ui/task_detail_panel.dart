import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/local_database.dart';
import 'flat_components.dart';
import 'task_editor_dialog.dart';
import 'theme.dart';

/// Opens task details in a left-sided sheet occupying at least 2/3 of the screen.
Future<void> showTaskDetailPanel(
  BuildContext context,
  String taskId,
) {
  return showLeftSideSheet<void>(
    context: context,
    barrierLabel: 'Close task details',
    builder: (_) => TaskDetailPanel(taskId: taskId),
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
  final _newTagController = TextEditingController();
  bool _submittingSubtask = false;
  bool _submittingComment = false;
  bool _showInlineTagForm = false;
  bool _creatingTag = false;

  @override
  void dispose() {
    _subtaskController.dispose();
    _commentController.dispose();
    _newTagController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final taskAsync = ref.watch(taskByIdProvider(widget.taskId));
    final subtasksAsync = ref.watch(subtasksProvider(widget.taskId));
    final commentsAsync = ref.watch(taskCommentsProvider(widget.taskId));
    final activityAsync = ref.watch(taskActivityProvider(widget.taskId));
    final allTagsAsync = ref.watch(tagsProvider);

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
          return LeftSheetScaffold(
            eyebrow: 'TASK',
            title: 'Task unavailable',
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'This task is no longer available.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Close'),
                  ),
                ],
              ),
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
        final role =
            ref.watch(currentWorkspaceRoleProvider).asData?.value ?? 'owner';
        final canToggle = canToggleTaskCompletion(role);

        return LeftSheetScaffold(
          eyebrow: task.projectName?.toUpperCase() ?? 'TASK DETAILS',
          title: task.title,
          headerActions: [
            OutlinedButton.icon(
              onPressed: () => _openEditSheet(task),
              icon: const Icon(Icons.edit_outlined, size: 15),
              label: const Text('Edit'),
            ),
            const SizedBox(width: 4),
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
                PopupMenuItem(value: 'delete', child: Text('Delete task')),
              ],
            ),
          ],
          body: LayoutBuilder(
            builder: (context, constraints) {
              final twoColumn = constraints.maxWidth >= 680;

              final mainColumn = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      OutlinedButton.icon(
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
                          size: 16,
                          color: task.status == 'completed'
                              ? p.positive
                              : p.textSecondary,
                        ),
                        label: Text(
                          task.status == 'completed'
                              ? 'Completed'
                              : 'Mark complete',
                        ),
                      ),
                      const SizedBox(width: 8),
                      FlatPill(
                        label: taskStatusLabel(task.status),
                        tone: taskStatusTone(p, task.status),
                      ),
                      const SizedBox(width: 6),
                      FlatPill(
                        label: priorityLabel(task.priority),
                        tone: priorityTone(p, task.priority),
                      ),
                    ],
                  ),
                  if (task.description.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    const EyebrowText('DESCRIPTION'),
                    const SizedBox(height: 8),
                    Text(
                      task.description,
                      style: Theme.of(
                        context,
                      ).textTheme.bodyMedium?.copyWith(color: p.textSecondary),
                    ),
                  ],
                  const SizedBox(height: 24),
                  // Subtasks
                  Row(
                    children: [
                      const EyebrowText('SUBTASKS'),
                      const SizedBox(width: 8),
                      if (subtasks.isNotEmpty)
                        Text(
                          '$completedSubtasks/${subtasks.length}',
                          style: TaskspaceTheme.monoStyle(
                            context,
                            fontSize: 11.5,
                            color: p.textMuted,
                          ),
                        ),
                    ],
                  ),
                  if (subtasks.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(
                        value: completedSubtasks / subtasks.length,
                        minHeight: 4,
                        color: p.accent,
                        backgroundColor: p.subtleSurface,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  if (subtasks.isNotEmpty)
                    Container(
                      decoration: BoxDecoration(
                        color: p.surface,
                        borderRadius: BorderRadius.circular(
                          TaskspaceTheme.cardRadius,
                        ),
                        border: Border.all(color: p.border),
                      ),
                      child: Column(
                        children: [
                          for (var i = 0; i < subtasks.length; i++) ...[
                            if (i > 0) Divider(height: 1, color: p.border),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              child: Row(
                                children: [
                                  Checkbox(
                                    visualDensity: VisualDensity.compact,
                                    value: subtasks[i].status == 'completed',
                                    onChanged: (_) =>
                                        _toggleSubtask(subtasks[i].id),
                                  ),
                                  Expanded(
                                    child: Text(
                                      subtasks[i].title,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(
                                            decoration:
                                                subtasks[i].status ==
                                                    'completed'
                                                ? TextDecoration.lineThrough
                                                : null,
                                            color:
                                                subtasks[i].status ==
                                                    'completed'
                                                ? p.textMuted
                                                : p.textPrimary,
                                          ),
                                    ),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: 'Remove subtask',
                                    onPressed: () =>
                                        _deleteSubtask(subtasks[i].id),
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 15,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  const SizedBox(height: 10),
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
                      OutlinedButton(
                        onPressed: _submittingSubtask ? null : _addSubtask,
                        child: const Text('Add'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  // Comments
                  Row(
                    children: [
                      const EyebrowText('COMMENTS'),
                      const SizedBox(width: 8),
                      if (comments.isNotEmpty)
                        Text(
                          '${comments.length}',
                          style: TaskspaceTheme.monoStyle(
                            context,
                            fontSize: 11.5,
                            color: p.textMuted,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (comments.isEmpty)
                    Text(
                      'No comments yet.',
                      style: Theme.of(context).textTheme.bodySmall,
                    )
                  else
                    for (final comment in comments) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: p.background,
                          borderRadius: BorderRadius.circular(
                            TaskspaceTheme.cardRadius,
                          ),
                          border: Border.all(color: p.border),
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
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    comment.authorName,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.labelLarge,
                                  ),
                                ),
                                Text(
                                  _formatTimestamp(context, comment.createdAt),
                                  style: TaskspaceTheme.monoStyle(
                                    context,
                                    fontSize: 11,
                                    color: p.textMuted,
                                  ),
                                ),
                                const SizedBox(width: 4),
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
                            const SizedBox(height: 8),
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
                ],
              );

              final sidebarColumn = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const EyebrowText('PROPERTIES'),
                  const SizedBox(height: 12),
                  _PropertiesCard(
                    task: task,
                    allTags: allTags,
                    showInlineTagForm: _showInlineTagForm,
                    newTagController: _newTagController,
                    creatingTag: _creatingTag,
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
                    onToggleTagForm: () => setState(
                      () => _showInlineTagForm = !_showInlineTagForm,
                    ),
                    onSubmitNewTag: () => _createAndAssignInlineTag(task),
                  ),
                  const SizedBox(height: 24),
                  const EyebrowText('ACTIVITY'),
                  const SizedBox(height: 12),
                  if (activity.isEmpty)
                    Text(
                      'No activity recorded yet.',
                      style: Theme.of(context).textTheme.bodySmall,
                    )
                  else
                    for (final item in activity)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 5),
                              child: Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: p.borderStrong,
                                  borderRadius: BorderRadius.circular(1),
                                ),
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
                                  const SizedBox(height: 2),
                                  Text(
                                    _formatTimestamp(context, item.createdAt),
                                    style: TaskspaceTheme.monoStyle(
                                      context,
                                      fontSize: 11,
                                      color: p.textMuted,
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

              if (twoColumn) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 6,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: mainColumn,
                      ),
                    ),
                    VerticalDivider(width: 1, color: p.border),
                    Expanded(
                      flex: 4,
                      child: Container(
                        color: p.background,
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(24),
                          child: sidebarColumn,
                        ),
                      ),
                    ),
                  ],
                );
              }

              return SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    mainColumn,
                    const SizedBox(height: 24),
                    Divider(height: 1, color: p.border),
                    const SizedBox(height: 24),
                    sidebarColumn,
                  ],
                ),
              );
            },
          ),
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

  Future<void> _openEditSheet(TaskRecord task) async {
    await showTaskEditorSheet(
      context,
      task: task,
      onSaved: () => invalidateWorkspaceData(ref),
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

  Future<void> _createAndAssignInlineTag(TaskRecord task) async {
    final name = _newTagController.text.trim();
    if (name.isEmpty) return;
    setState(() => _creatingTag = true);
    try {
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
      if (mounted) {
        setState(() {
          _newTagController.clear();
          _showInlineTagForm = false;
        });
      }
    } finally {
      if (mounted) setState(() => _creatingTag = false);
    }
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
          OutlinedButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: context.palette.negative,
              foregroundColor: Colors.white,
              side: BorderSide(color: context.palette.negative),
            ),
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
    required this.showInlineTagForm,
    required this.newTagController,
    required this.creatingTag,
    required this.onStatusChanged,
    required this.onPriorityChanged,
    required this.onSelectDueDate,
    required this.onClearDueDate,
    required this.onToggleTag,
    required this.onToggleTagForm,
    required this.onSubmitNewTag,
  });

  final TaskRecord task;
  final List<TagRecord> allTags;
  final bool showInlineTagForm;
  final TextEditingController newTagController;
  final bool creatingTag;
  final ValueChanged<String> onStatusChanged;
  final ValueChanged<String> onPriorityChanged;
  final VoidCallback onSelectDueDate;
  final VoidCallback onClearDueDate;
  final void Function(TagRecord tag, bool assign) onToggleTag;
  final VoidCallback onToggleTagForm;
  final VoidCallback onSubmitNewTag;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final assignedTagIds = task.tags.map((t) => t.id).toSet();

    return FlatCard(
      padding: const EdgeInsets.all(16),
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
          Divider(height: 18, color: p.border),
          _PropertyRow(
            label: 'Priority',
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                isDense: true,
                value: task.priority,
                items: kPriorities
                    .map(
                      (pr) => DropdownMenuItem(
                        value: pr,
                        child: Text(priorityLabel(pr)),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) onPriorityChanged(v);
                },
              ),
            ),
          ),
          Divider(height: 18, color: p.border),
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
                  icon: const Icon(Icons.calendar_today_outlined, size: 14),
                  label: Text(
                    task.dueAt == null
                        ? 'Set due date'
                        : MaterialLocalizations.of(
                            context,
                          ).formatMediumDate(task.dueAt!),
                    style: task.isOverdue
                        ? TextStyle(
                            color: p.negative,
                            fontWeight: FontWeight.w600,
                          )
                        : TextStyle(color: p.textPrimary),
                  ),
                ),
                if (task.dueAt != null)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Clear due date',
                    onPressed: onClearDueDate,
                    icon: const Icon(Icons.close_rounded, size: 14),
                  ),
              ],
            ),
          ),
          Divider(height: 18, color: p.border),
          _PropertyRow(
            label: 'Assignees',
            child: Text(
              task.assigneeNames.isEmpty
                  ? 'Unassigned'
                  : task.assigneeNames.join(', '),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          Divider(height: 18, color: p.border),
          Row(
            children: [
              Text('Tags', style: Theme.of(context).textTheme.bodySmall),
              const Spacer(),
              TextButton.icon(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: onToggleTagForm,
                icon: Icon(
                  showInlineTagForm ? Icons.close_rounded : Icons.add_rounded,
                  size: 14,
                ),
                label: Text(showInlineTagForm ? 'Close' : 'Tag'),
              ),
            ],
          ),
          if (showInlineTagForm) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: newTagController,
                    enabled: !creatingTag,
                    maxLength: 40,
                    decoration: const InputDecoration(
                      hintText: 'Tag name…',
                      counterText: '',
                    ),
                    onSubmitted: (_) => onSubmitNewTag(),
                  ),
                ),
                const SizedBox(width: 6),
                OutlinedButton(
                  onPressed: creatingTag ? null : onSubmitNewTag,
                  child: const Text('Add'),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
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
          width: 84,
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
        Expanded(
          child: Align(alignment: Alignment.centerLeft, child: child),
        ),
      ],
    );
  }
}
