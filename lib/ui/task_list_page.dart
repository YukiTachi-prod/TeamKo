import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/local_database.dart';
import 'task_editor_dialog.dart';

enum TaskViewMode { list, board, table }

class TaskListPage extends StatelessWidget {
  const TaskListPage({
    required this.assignedToMe,
    this.projectId,
    super.key,
  });

  final bool assignedToMe;
  final String? projectId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1220),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 30, 28, 24),
              child: TaskWorkspaceView(
                assignedToMe: assignedToMe,
                projectId: projectId,
                showHeader: true,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class TaskWorkspaceView extends ConsumerStatefulWidget {
  const TaskWorkspaceView({
    required this.assignedToMe,
    this.projectId,
    this.showHeader = false,
    super.key,
  });

  final bool assignedToMe;
  final String? projectId;
  final bool showHeader;

  @override
  ConsumerState<TaskWorkspaceView> createState() => _TaskWorkspaceViewState();
}

class _TaskWorkspaceViewState extends ConsumerState<TaskWorkspaceView> {
  TaskViewMode _viewMode = TaskViewMode.list;
  String _searchQuery = '';
  String? _statusFilter;
  String? _priorityFilter;
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = TaskQuery(
      assignedToMe: widget.assignedToMe,
      projectId: widget.projectId,
    );
    final tasksAsync = ref.watch(taskQueryProvider(query));
    final colors = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.showHeader) ...[
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.assignedToMe ? 'My tasks' : 'All tasks',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 5),
                    Text(
                      widget.assignedToMe
                          ? 'Work assigned to you in this workspace.'
                          : 'Plan, prioritize, and keep your work moving.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: () => _openEditor(context),
                icon: const Icon(Icons.add_rounded),
                label: const Text('New task'),
              ),
            ],
          ),
          const SizedBox(height: 18),
        ],
        _Toolbar(
          viewMode: _viewMode,
          searchController: _searchController,
          statusFilter: _statusFilter,
          priorityFilter: _priorityFilter,
          showAddButton: !widget.showHeader,
          onViewModeChanged: (mode) => setState(() => _viewMode = mode),
          onSearchChanged: (value) =>
              setState(() => _searchQuery = value.trim().toLowerCase()),
          onStatusFilterChanged: (value) =>
              setState(() => _statusFilter = value),
          onPriorityFilterChanged: (value) =>
              setState(() => _priorityFilter = value),
          onClearFilters: () => setState(() {
            _searchController.clear();
            _searchQuery = '';
            _statusFilter = null;
            _priorityFilter = null;
          }),
          onNewTask: () => _openEditor(context),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: tasksAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Could not load tasks from this device.'),
                  TextButton(
                    onPressed: () => ref.invalidate(taskQueryProvider(query)),
                    child: const Text('Try again'),
                  ),
                ],
              ),
            ),
            data: (allItems) {
              final items = _applyFilters(allItems);
              if (allItems.isEmpty && _viewMode != TaskViewMode.board) {
                return _EmptyTasks(onCreate: () => _openEditor(context));
              }
              if (items.isEmpty && _viewMode != TaskViewMode.board) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('No tasks match the current filters.'),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () => setState(() {
                          _searchController.clear();
                          _searchQuery = '';
                          _statusFilter = null;
                          _priorityFilter = null;
                        }),
                        child: const Text('Clear filters'),
                      ),
                    ],
                  ),
                );
              }
              return switch (_viewMode) {
                TaskViewMode.list => _TaskListView(
                  items: items,
                  showProject: widget.projectId == null,
                  onToggleComplete: _toggleComplete,
                  onEdit: (task) => _openEditor(context, task: task),
                  onDuplicate: _duplicateTask,
                  onDelete: (task) => _deleteTask(context, task),
                ),
                TaskViewMode.board => _TaskBoardView(
                  items: items,
                  showProject: widget.projectId == null,
                  onMoveStatus: _moveTaskStatus,
                  onAddInStatus: (status) =>
                      _openEditor(context, initialStatus: status),
                  onEdit: (task) => _openEditor(context, task: task),
                  onDuplicate: _duplicateTask,
                  onDelete: (task) => _deleteTask(context, task),
                ),
                TaskViewMode.table => _TaskTableView(
                  items: items,
                  showProject: widget.projectId == null,
                  onEdit: (task) => _openEditor(context, task: task),
                  onStatusChanged: _moveTaskStatus,
                ),
              };
            },
          ),
        ),
      ],
    );
  }

  List<TaskRecord> _applyFilters(List<TaskRecord> items) {
    return items.where((task) {
      if (_statusFilter != null && task.status != _statusFilter) return false;
      if (_priorityFilter != null && task.priority != _priorityFilter) {
        return false;
      }
      if (_searchQuery.isNotEmpty) {
        final haystack =
            '${task.title} ${task.description} ${task.projectName ?? ''} ${task.assigneeNames.join(' ')}'
                .toLowerCase();
        if (!haystack.contains(_searchQuery)) return false;
      }
      return true;
    }).toList(growable: false);
  }

  Future<void> _openEditor(
    BuildContext context, {
    TaskRecord? task,
    String? initialStatus,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (context) => TaskEditorDialog(
        task: task,
        initialProjectId: widget.projectId,
        initialStatus: initialStatus,
        onSaved: () => invalidateWorkspaceData(ref),
      ),
    );
  }

  Future<void> _toggleComplete(TaskRecord task) async {
    final next = task.status == 'completed' ? 'todo' : 'completed';
    await ref.read(localDatabaseProvider).updateTaskStatus(task.id, next);
    invalidateWorkspaceData(ref);
  }

  Future<void> _moveTaskStatus(TaskRecord task, String newStatus) async {
    if (task.status == newStatus) return;
    await ref.read(localDatabaseProvider).updateTaskStatus(task.id, newStatus);
    invalidateWorkspaceData(ref);
  }

  Future<void> _duplicateTask(TaskRecord task) async {
    await ref.read(localDatabaseProvider).duplicateTask(task.id);
    invalidateWorkspaceData(ref);
  }

  Future<void> _deleteTask(BuildContext context, TaskRecord task) async {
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
    invalidateWorkspaceData(ref);
  }
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.viewMode,
    required this.searchController,
    required this.statusFilter,
    required this.priorityFilter,
    required this.showAddButton,
    required this.onViewModeChanged,
    required this.onSearchChanged,
    required this.onStatusFilterChanged,
    required this.onPriorityFilterChanged,
    required this.onClearFilters,
    required this.onNewTask,
  });

  final TaskViewMode viewMode;
  final TextEditingController searchController;
  final String? statusFilter;
  final String? priorityFilter;
  final bool showAddButton;
  final ValueChanged<TaskViewMode> onViewModeChanged;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<String?> onStatusFilterChanged;
  final ValueChanged<String?> onPriorityFilterChanged;
  final VoidCallback onClearFilters;
  final VoidCallback onNewTask;

  @override
  Widget build(BuildContext context) {
    final hasFilters =
        searchController.text.isNotEmpty ||
        statusFilter != null ||
        priorityFilter != null;

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SegmentedButton<TaskViewMode>(
          showSelectedIcon: false,
          selected: {viewMode},
          onSelectionChanged: (set) => onViewModeChanged(set.first),
          segments: const [
            ButtonSegment(
              value: TaskViewMode.list,
              icon: Icon(Icons.view_list_outlined, size: 17),
              label: Text('List'),
            ),
            ButtonSegment(
              value: TaskViewMode.board,
              icon: Icon(Icons.view_kanban_outlined, size: 17),
              label: Text('Board'),
            ),
            ButtonSegment(
              value: TaskViewMode.table,
              icon: Icon(Icons.table_rows_outlined, size: 17),
              label: Text('Table'),
            ),
          ],
        ),
        SizedBox(
          width: 210,
          child: TextField(
            controller: searchController,
            onChanged: onSearchChanged,
            decoration: const InputDecoration(
              isDense: true,
              hintText: 'Search tasks…',
              prefixIcon: Icon(Icons.search_rounded, size: 18),
              border: OutlineInputBorder(),
              contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            ),
          ),
        ),
        _FilterDropdown(
          label: 'Status',
          value: statusFilter,
          items: {
            for (final s in kTaskStatuses) s: taskStatusLabel(s),
          },
          onChanged: onStatusFilterChanged,
        ),
        _FilterDropdown(
          label: 'Priority',
          value: priorityFilter,
          items: {
            for (final p in kPriorities) p: priorityLabel(p),
          },
          onChanged: onPriorityFilterChanged,
        ),
        if (hasFilters)
          TextButton(
            onPressed: onClearFilters,
            child: const Text('Clear'),
          ),
        if (showAddButton)
          FilledButton.icon(
            onPressed: onNewTask,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('New task'),
          ),
      ],
    );
  }
}

class _FilterDropdown extends StatelessWidget {
  const _FilterDropdown({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final String label;
  final String? value;
  final Map<String, String> items;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String?>(
          value: value,
          isDense: true,
          hint: Text(label, style: Theme.of(context).textTheme.bodySmall),
          items: [
            DropdownMenuItem<String?>(
              value: null,
              child: Text('All $label'),
            ),
            ...items.entries.map(
              (e) => DropdownMenuItem<String?>(
                value: e.key,
                child: Text(e.value),
              ),
            ),
          ],
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _TaskListView extends StatelessWidget {
  const _TaskListView({
    required this.items,
    required this.showProject,
    required this.onToggleComplete,
    required this.onEdit,
    required this.onDuplicate,
    required this.onDelete,
  });

  final List<TaskRecord> items;
  final bool showProject;
  final ValueChanged<TaskRecord> onToggleComplete;
  final ValueChanged<TaskRecord> onEdit;
  final ValueChanged<TaskRecord> onDuplicate;
  final ValueChanged<TaskRecord> onDelete;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final task = items[index];
        return _TaskTile(
          task: task,
          showProject: showProject,
          onToggleComplete: () => onToggleComplete(task),
          onEdit: () => onEdit(task),
          onDuplicate: () => onDuplicate(task),
          onDelete: () => onDelete(task),
        );
      },
    );
  }
}

class _TaskBoardView extends StatelessWidget {
  const _TaskBoardView({
    required this.items,
    required this.showProject,
    required this.onMoveStatus,
    required this.onAddInStatus,
    required this.onEdit,
    required this.onDuplicate,
    required this.onDelete,
  });

  final List<TaskRecord> items;
  final bool showProject;
  final void Function(TaskRecord task, String newStatus) onMoveStatus;
  final ValueChanged<String> onAddInStatus;
  final ValueChanged<TaskRecord> onEdit;
  final ValueChanged<TaskRecord> onDuplicate;
  final ValueChanged<TaskRecord> onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: kTaskStatuses.length,
      separatorBuilder: (_, _) => const SizedBox(width: 12),
      itemBuilder: (context, index) {
        final status = kTaskStatuses[index];
        final columnTasks = items
            .where((t) => t.status == status)
            .toList(growable: false);

        return DragTarget<TaskRecord>(
          onWillAcceptWithDetails: (details) => details.data.status != status,
          onAcceptWithDetails: (details) => onMoveStatus(details.data, status),
          builder: (context, candidateData, _) {
            final isHighlighted = candidateData.isNotEmpty;
            return Container(
              width: 276,
              decoration: BoxDecoration(
                color: isHighlighted
                    ? colors.primary.withValues(alpha: 0.08)
                    : colors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isHighlighted
                      ? colors.primary
                      : Theme.of(context).dividerColor,
                ),
              ),
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${taskStatusLabel(status)} (${columnTasks.length})',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Add task to ${taskStatusLabel(status)}',
                        onPressed: () => onAddInStatus(status),
                        icon: const Icon(Icons.add_rounded, size: 18),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: columnTasks.isEmpty
                        ? Center(
                            child: Text(
                              'Drop tasks here',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: colors.onSurfaceVariant),
                            ),
                          )
                        : ListView.separated(
                            itemCount: columnTasks.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, cardIndex) {
                              final task = columnTasks[cardIndex];
                              final card = _BoardTaskCard(
                                task: task,
                                showProject: showProject,
                                onEdit: () => onEdit(task),
                                onDuplicate: () => onDuplicate(task),
                                onDelete: () => onDelete(task),
                              );
                              return Draggable<TaskRecord>(
                                data: task,
                                feedback: Material(
                                  elevation: 6,
                                  borderRadius: BorderRadius.circular(12),
                                  child: SizedBox(width: 252, child: card),
                                ),
                                childWhenDragging: Opacity(
                                  opacity: 0.4,
                                  child: card,
                                ),
                                child: card,
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _BoardTaskCard extends StatelessWidget {
  const _BoardTaskCard({
    required this.task,
    required this.showProject,
    required this.onEdit,
    required this.onDuplicate,
    required this.onDelete,
  });

  final TaskRecord task;
  final bool showProject;
  final VoidCallback onEdit;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      task.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        decoration: task.status == 'completed'
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                  ),
                  PopupMenuButton<String>(
                    padding: EdgeInsets.zero,
                    iconSize: 18,
                    tooltip: 'Task actions',
                    onSelected: (action) {
                      if (action == 'edit') onEdit();
                      if (action == 'duplicate') onDuplicate();
                      if (action == 'delete') onDelete();
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'edit', child: Text('Edit')),
                      PopupMenuItem(
                        value: 'duplicate',
                        child: Text('Duplicate'),
                      ),
                      PopupMenuItem(value: 'delete', child: Text('Delete')),
                    ],
                  ),
                ],
              ),
              if (task.description.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  task.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 5,
                children: [
                  _MetadataPill(label: priorityLabel(task.priority)),
                  if (showProject && task.projectName != null)
                    _MetadataPill(label: task.projectName!),
                  if (task.dueAt != null)
                    _MetadataPill(
                      label: MaterialLocalizations.of(
                        context,
                      ).formatShortDate(task.dueAt!),
                      highlightError: task.isOverdue,
                    ),
                  if (task.assigneeNames.isNotEmpty)
                    _MetadataPill(label: task.assigneeNames.join(', ')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TaskTableView extends StatelessWidget {
  const _TaskTableView({
    required this.items,
    required this.showProject,
    required this.onEdit,
    required this.onStatusChanged,
  });

  final List<TaskRecord> items;
  final bool showProject;
  final ValueChanged<TaskRecord> onEdit;
  final void Function(TaskRecord task, String newStatus) onStatusChanged;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            showCheckboxColumn: false,
            columns: [
              const DataColumn(label: Text('Task')),
              const DataColumn(label: Text('Status')),
              const DataColumn(label: Text('Priority')),
              if (showProject) const DataColumn(label: Text('Project')),
              const DataColumn(label: Text('Assignees')),
              const DataColumn(label: Text('Due date')),
            ],
            rows: items.map((task) {
              return DataRow(
                onSelectChanged: (_) => onEdit(task),
                cells: [
                  DataCell(
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 280),
                      child: Text(
                        task.title,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w500,
                          decoration: task.status == 'completed'
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                    ),
                  ),
                  DataCell(
                    DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: task.status,
                        isDense: true,
                        items: kTaskStatuses
                            .map(
                              (s) => DropdownMenuItem(
                                value: s,
                                child: Text(taskStatusLabel(s)),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value != null) onStatusChanged(task, value);
                        },
                      ),
                    ),
                  ),
                  DataCell(Text(priorityLabel(task.priority))),
                  if (showProject) DataCell(Text(task.projectName ?? '—')),
                  DataCell(
                    Text(
                      task.assigneeNames.isEmpty
                          ? 'Unassigned'
                          : task.assigneeNames.join(', '),
                    ),
                  ),
                  DataCell(
                    Text(
                      task.dueAt == null
                          ? '—'
                          : localizations.formatMediumDate(task.dueAt!),
                      style: task.isOverdue
                          ? TextStyle(
                              color: Theme.of(context).colorScheme.error,
                              fontWeight: FontWeight.w600,
                            )
                          : null,
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}

class _TaskTile extends StatelessWidget {
  const _TaskTile({
    required this.task,
    required this.showProject,
    required this.onToggleComplete,
    required this.onEdit,
    required this.onDuplicate,
    required this.onDelete,
  });

  final TaskRecord task;
  final bool showProject;
  final VoidCallback onToggleComplete;
  final VoidCallback onEdit;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: ListTile(
        onTap: onEdit,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        leading: IconButton(
          tooltip: task.status == 'completed'
              ? 'Mark as To Do'
              : 'Mark as completed',
          onPressed: onToggleComplete,
          icon: Icon(
            task.status == 'completed'
                ? Icons.check_circle_rounded
                : task.status == 'in_progress'
                ? Icons.play_circle_outline_rounded
                : Icons.radio_button_unchecked_rounded,
            color: task.status == 'completed'
                ? colors.primary
                : colors.onSurfaceVariant,
          ),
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
                _MetadataPill(label: taskStatusLabel(task.status)),
                _MetadataPill(
                  label: '${priorityLabel(task.priority)} priority',
                ),
                if (showProject && task.projectName != null)
                  _MetadataPill(label: task.projectName!),
                if (task.assigneeNames.isNotEmpty)
                  _MetadataPill(label: task.assigneeNames.join(', ')),
                if (task.dueAt != null)
                  _MetadataPill(
                    label:
                        'Due ${MaterialLocalizations.of(context).formatMediumDate(task.dueAt!)}',
                    highlightError: task.isOverdue,
                  ),
              ],
            ),
          ],
        ),
        trailing: PopupMenuButton<String>(
          tooltip: 'Task actions',
          onSelected: (action) {
            if (action == 'edit') onEdit();
            if (action == 'duplicate') onDuplicate();
            if (action == 'delete') onDelete();
          },
          itemBuilder: (context) => const [
            PopupMenuItem(value: 'edit', child: Text('Edit task')),
            PopupMenuItem(value: 'duplicate', child: Text('Duplicate task')),
            PopupMenuItem(value: 'delete', child: Text('Delete task')),
          ],
        ),
      ),
    );
  }
}

class _MetadataPill extends StatelessWidget {
  const _MetadataPill({required this.label, this.highlightError = false});

  final String label;
  final bool highlightError;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: highlightError
            ? colors.errorContainer
            : colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: highlightError ? colors.onErrorContainer : null,
        ),
      ),
    );
  }
}

class _EmptyTasks extends StatelessWidget {
  const _EmptyTasks({required this.onCreate});

  final VoidCallback onCreate;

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
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: onCreate,
          icon: const Icon(Icons.add_rounded),
          label: const Text('New task'),
        ),
      ],
    ),
  );
}
