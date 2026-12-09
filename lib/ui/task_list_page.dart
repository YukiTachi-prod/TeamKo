import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/local_database.dart';
import 'flat_components.dart';
import 'task_detail_panel.dart';
import 'task_editor_dialog.dart';
import 'theme.dart';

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
            constraints: const BoxConstraints(
              maxWidth: TaskspaceTheme.maxContainerWidth,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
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
  String? _assigneeFilter;
  String? _projectFilter;
  String? _deadlineFilter;
  String? _tagFilter;
  String _sortBy = 'default';
  String? _activeSavedViewId;
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool get _hasActiveFilters =>
      _searchQuery.isNotEmpty ||
      _statusFilter != null ||
      _priorityFilter != null ||
      _assigneeFilter != null ||
      _projectFilter != null ||
      _deadlineFilter != null ||
      _tagFilter != null ||
      _sortBy != 'default';

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _searchQuery = '';
      _statusFilter = null;
      _priorityFilter = null;
      _assigneeFilter = null;
      _projectFilter = null;
      _deadlineFilter = null;
      _tagFilter = null;
      _sortBy = 'default';
      _activeSavedViewId = null;
    });
  }

  void _applySavedView(SavedViewRecord view) {
    setState(() {
      _activeSavedViewId = view.id;
      _viewMode = switch (view.viewMode) {
        'board' => TaskViewMode.board,
        'table' => TaskViewMode.table,
        _ => TaskViewMode.list,
      };
      _sortBy = kTaskSortOptions.contains(view.sortBy)
          ? view.sortBy
          : 'default';
      final f = view.filters;
      final q = (f['search'] as String?) ?? '';
      _searchController.text = q;
      _searchQuery = q.trim().toLowerCase();
      _statusFilter = f['status'] as String?;
      _priorityFilter = f['priority'] as String?;
      _assigneeFilter = f['assignee'] as String?;
      _projectFilter = widget.projectId == null
          ? f['project'] as String?
          : null;
      _deadlineFilter = f['deadline'] as String?;
      _tagFilter = f['tag'] as String?;
    });
  }

  Future<void> _saveCurrentView(BuildContext context) async {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final activeFilterLabels = <String>[
      'Layout: ${_viewMode.name}',
      if (_searchQuery.isNotEmpty) 'Search: "${_searchController.text.trim()}"',
      if (_statusFilter != null) 'Status: ${taskStatusLabel(_statusFilter!)}',
      if (_priorityFilter != null)
        'Priority: ${priorityLabel(_priorityFilter!)}',
      if (_deadlineFilter != null)
        'Deadline: ${deadlineFilterLabel(_deadlineFilter!)}',
      if (_sortBy != 'default') 'Sort: ${taskSortLabel(_sortBy)}',
    ];

    final name = await showLeftSideSheet<String?>(
      context: context,
      barrierLabel: 'Close save view',
      builder: (sheetContext) => LeftSheetScaffold(
        eyebrow: 'SAVED VIEWS',
        title: 'Save current view',
        subtitle:
            'Store this layout, filter set, and sort order for quick reuse.',
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Form(
              key: formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const EyebrowText('VIEW NAME'),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: controller,
                    autofocus: true,
                    maxLength: 80,
                    decoration: const InputDecoration(
                      labelText: 'View name',
                      hintText: 'e.g. Urgent this week',
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Enter a view name.';
                      }
                      return null;
                    },
                    onFieldSubmitted: (v) {
                      if (formKey.currentState!.validate()) {
                        Navigator.of(sheetContext).pop(v);
                      }
                    },
                  ),
                  const SizedBox(height: 20),
                  const EyebrowText('CAPTURED FILTERS'),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final label in activeFilterLabels)
                        FlatPill(label: label),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        footer: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            OutlinedButton(
              onPressed: () => Navigator.of(sheetContext).pop(),
              child: const Text('Cancel'),
            ),
            const SizedBox(width: 10),
            FilledButton(
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                Navigator.of(sheetContext).pop(controller.text);
              },
              child: const Text('Save view'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (name == null || name.trim().isEmpty) return;
    final workspace = await ref.read(currentWorkspaceProvider.future);
    final filters = <String, Object?>{
      if (_searchQuery.isNotEmpty) 'search': _searchController.text.trim(),
      if (_statusFilter != null) 'status': _statusFilter,
      if (_priorityFilter != null) 'priority': _priorityFilter,
      if (_assigneeFilter != null) 'assignee': _assigneeFilter,
      if (_projectFilter != null && widget.projectId == null)
        'project': _projectFilter,
      if (_deadlineFilter != null) 'deadline': _deadlineFilter,
      if (_tagFilter != null) 'tag': _tagFilter,
    };
    final created = await ref
        .read(localDatabaseProvider)
        .createSavedView(
          workspaceId: workspace.id,
          name: name,
          viewMode: _viewMode.name,
          filters: filters,
          sortBy: _sortBy,
        );
    ref.invalidate(savedViewsProvider);
    if (mounted) setState(() => _activeSavedViewId = created.id);
  }

  Future<void> _deleteSavedView(SavedViewRecord view) async {
    await ref.read(localDatabaseProvider).deleteSavedView(view.id);
    ref.invalidate(savedViewsProvider);
    if (_activeSavedViewId == view.id && mounted) {
      setState(() => _activeSavedViewId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = TaskQuery(
      assignedToMe: widget.assignedToMe,
      projectId: widget.projectId,
    );
    final tasksAsync = ref.watch(taskQueryProvider(query));
    final members =
        ref.watch(membersProvider).asData?.value ?? const <MemberRecord>[];
    final projects =
        ref.watch(projectsProvider(false)).asData?.value ??
        const <ProjectRecord>[];
    final tags = ref.watch(tagsProvider).asData?.value ?? const <TagRecord>[];
    final savedViews =
        ref.watch(savedViewsProvider).asData?.value ??
        const <SavedViewRecord>[];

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
                    EyebrowText(widget.assignedToMe ? 'ASSIGNED' : 'TASKS'),
                    const SizedBox(height: 6),
                    Text(
                      widget.assignedToMe ? 'My tasks' : 'All tasks',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.assignedToMe
                          ? 'Work assigned to you in this workspace.'
                          : 'Plan, prioritize, and track team deliverables.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: () => _openEditor(context),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('New task'),
              ),
            ],
          ),
          const SizedBox(height: 18),
        ],
        if (savedViews.isNotEmpty) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final view in savedViews) ...[
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: InputChip(
                      selected: _activeSavedViewId == view.id,
                      avatar: const Icon(
                        Icons.bookmark_outline_rounded,
                        size: 15,
                      ),
                      label: Text(view.name),
                      onPressed: () => _applySavedView(view),
                      onDeleted: () => _deleteSavedView(view),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        _Toolbar(
          viewMode: _viewMode,
          searchController: _searchController,
          statusFilter: _statusFilter,
          priorityFilter: _priorityFilter,
          assigneeFilter: _assigneeFilter,
          projectFilter: widget.projectId == null ? _projectFilter : null,
          deadlineFilter: _deadlineFilter,
          tagFilter: _tagFilter,
          sortBy: _sortBy,
          members: members,
          projects: widget.projectId == null ? projects : const [],
          tags: tags,
          hasFilters: _hasActiveFilters,
          showAddButton: !widget.showHeader,
          onViewModeChanged: (mode) => setState(() {
            _viewMode = mode;
            _activeSavedViewId = null;
          }),
          onSearchChanged: (value) => setState(() {
            _searchQuery = value.trim().toLowerCase();
            _activeSavedViewId = null;
          }),
          onStatusFilterChanged: (value) => setState(() {
            _statusFilter = value;
            _activeSavedViewId = null;
          }),
          onPriorityFilterChanged: (value) => setState(() {
            _priorityFilter = value;
            _activeSavedViewId = null;
          }),
          onAssigneeFilterChanged: (value) => setState(() {
            _assigneeFilter = value;
            _activeSavedViewId = null;
          }),
          onProjectFilterChanged: (value) => setState(() {
            _projectFilter = value;
            _activeSavedViewId = null;
          }),
          onDeadlineFilterChanged: (value) => setState(() {
            _deadlineFilter = value;
            _activeSavedViewId = null;
          }),
          onTagFilterChanged: (value) => setState(() {
            _tagFilter = value;
            _activeSavedViewId = null;
          }),
          onSortChanged: (value) => setState(() {
            _sortBy = value;
            _activeSavedViewId = null;
          }),
          onClearFilters: _clearFilters,
          onSaveView: () => _saveCurrentView(context),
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
              final items = _applyFiltersAndSort(allItems);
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
                      OutlinedButton(
                        onPressed: _clearFilters,
                        child: const Text('Clear filters'),
                      ),
                    ],
                  ),
                );
              }
              final role =
                  ref.watch(currentWorkspaceRoleProvider).asData?.value ??
                  'owner';
              final canToggle = canToggleTaskCompletion(role);
              return switch (_viewMode) {
                TaskViewMode.list => _TaskListView(
                  items: items,
                  showProject: widget.projectId == null,
                  canToggleComplete: canToggle,
                  onToggleComplete: _toggleComplete,
                  onOpenDetail: (task) => showTaskDetailPanel(context, task.id),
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
                  onOpenDetail: (task) => showTaskDetailPanel(context, task.id),
                  onEdit: (task) => _openEditor(context, task: task),
                  onDuplicate: _duplicateTask,
                  onDelete: (task) => _deleteTask(context, task),
                ),
                TaskViewMode.table => _TaskTableView(
                  items: items,
                  showProject: widget.projectId == null,
                  canToggleComplete: canToggle,
                  onToggleComplete: _toggleComplete,
                  onOpenDetail: (task) => showTaskDetailPanel(context, task.id),
                  onStatusChanged: _moveTaskStatus,
                ),
              };
            },
          ),
        ),
      ],
    );
  }

  List<TaskRecord> _applyFiltersAndSort(List<TaskRecord> items) {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final nextWeekEnd = todayStart.add(const Duration(days: 8));

    final filtered = items.where((task) {
      if (_statusFilter != null && task.status != _statusFilter) return false;
      if (_priorityFilter != null && task.priority != _priorityFilter) {
        return false;
      }
      if (_assigneeFilter != null &&
          !task.assigneeIds.contains(_assigneeFilter)) {
        return false;
      }
      if (_projectFilter != null && task.projectId != _projectFilter) {
        return false;
      }
      if (_tagFilter != null && !task.tags.any((t) => t.id == _tagFilter)) {
        return false;
      }
      if (_deadlineFilter != null) {
        switch (_deadlineFilter) {
          case 'overdue':
            if (!task.isOverdue) return false;
          case 'today':
            if (!task.isDueToday) return false;
          case 'upcoming':
            if (task.dueAt == null ||
                task.dueAt!.isBefore(todayStart) ||
                !task.dueAt!.isBefore(nextWeekEnd)) {
              return false;
            }
          case 'no_due_date':
            if (task.dueAt != null) return false;
        }
      }
      if (_searchQuery.isNotEmpty) {
        final tagNames = task.tags.map((t) => t.name).join(' ');
        final haystack =
            '${task.title} ${task.description} ${task.projectName ?? ''} ${task.assigneeNames.join(' ')} $tagNames'
                .toLowerCase();
        if (!haystack.contains(_searchQuery)) return false;
      }
      return true;
    }).toList();

    switch (_sortBy) {
      case 'due_asc':
        filtered.sort((a, b) {
          if (a.dueAt == null && b.dueAt == null) return 0;
          if (a.dueAt == null) return 1;
          if (b.dueAt == null) return -1;
          return a.dueAt!.compareTo(b.dueAt!);
        });
      case 'due_desc':
        filtered.sort((a, b) {
          if (a.dueAt == null && b.dueAt == null) return 0;
          if (a.dueAt == null) return 1;
          if (b.dueAt == null) return -1;
          return b.dueAt!.compareTo(a.dueAt!);
        });
      case 'priority_desc':
        filtered.sort(
          (a, b) =>
              priorityWeight(b.priority).compareTo(priorityWeight(a.priority)),
        );
      case 'priority_asc':
        filtered.sort(
          (a, b) =>
              priorityWeight(a.priority).compareTo(priorityWeight(b.priority)),
        );
      case 'updated_desc':
        filtered.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      case 'title_asc':
        filtered.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
      default:
        break;
    }

    return filtered;
  }

  Future<void> _openEditor(
    BuildContext context, {
    TaskRecord? task,
    String? initialStatus,
  }) async {
    await showTaskEditorSheet(
      context,
      task: task,
      initialProjectId: widget.projectId,
      initialStatus: initialStatus,
      onSaved: () => invalidateWorkspaceData(ref),
    );
  }

  Future<void> _toggleComplete(TaskRecord task) async {
    final role = await ref.read(currentWorkspaceRoleProvider.future);
    if (!canToggleTaskCompletion(role)) return;
    final next = task.status == 'completed' ? 'todo' : 'completed';
    await ref.read(localDatabaseProvider).updateTaskStatus(task.id, next);
    invalidateWorkspaceData(ref);
  }

  Future<void> _moveTaskStatus(TaskRecord task, String newStatus) async {
    if (task.status == newStatus) return;
    final role = await ref.read(currentWorkspaceRoleProvider.future);
    if (!canToggleTaskCompletion(role)) return;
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
    required this.assigneeFilter,
    required this.projectFilter,
    required this.deadlineFilter,
    required this.tagFilter,
    required this.sortBy,
    required this.members,
    required this.projects,
    required this.tags,
    required this.hasFilters,
    required this.showAddButton,
    required this.onViewModeChanged,
    required this.onSearchChanged,
    required this.onStatusFilterChanged,
    required this.onPriorityFilterChanged,
    required this.onAssigneeFilterChanged,
    required this.onProjectFilterChanged,
    required this.onDeadlineFilterChanged,
    required this.onTagFilterChanged,
    required this.onSortChanged,
    required this.onClearFilters,
    required this.onSaveView,
    required this.onNewTask,
  });

  final TaskViewMode viewMode;
  final TextEditingController searchController;
  final String? statusFilter;
  final String? priorityFilter;
  final String? assigneeFilter;
  final String? projectFilter;
  final String? deadlineFilter;
  final String? tagFilter;
  final String sortBy;
  final List<MemberRecord> members;
  final List<ProjectRecord> projects;
  final List<TagRecord> tags;
  final bool hasFilters;
  final bool showAddButton;
  final ValueChanged<TaskViewMode> onViewModeChanged;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<String?> onStatusFilterChanged;
  final ValueChanged<String?> onPriorityFilterChanged;
  final ValueChanged<String?> onAssigneeFilterChanged;
  final ValueChanged<String?> onProjectFilterChanged;
  final ValueChanged<String?> onDeadlineFilterChanged;
  final ValueChanged<String?> onTagFilterChanged;
  final ValueChanged<String> onSortChanged;
  final VoidCallback onClearFilters;
  final VoidCallback onSaveView;
  final VoidCallback onNewTask;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final validAssignee = members.any((m) => m.userId == assigneeFilter)
        ? assigneeFilter
        : null;
    final validProject = projects.any((pr) => pr.id == projectFilter)
        ? projectFilter
        : null;
    final validTag = tags.any((t) => t.id == tagFilter) ? tagFilter : null;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SegmentedButton<TaskViewMode>(
          showSelectedIcon: false,
          selected: {viewMode},
          onSelectionChanged: (set) => onViewModeChanged(set.first),
          segments: const [
            ButtonSegment(
              value: TaskViewMode.list,
              icon: Icon(Icons.view_list_outlined, size: 16),
              label: Text('List'),
            ),
            ButtonSegment(
              value: TaskViewMode.board,
              icon: Icon(Icons.view_kanban_outlined, size: 16),
              label: Text('Board'),
            ),
            ButtonSegment(
              value: TaskViewMode.table,
              icon: Icon(Icons.table_rows_outlined, size: 16),
              label: Text('Table'),
            ),
          ],
        ),
        SizedBox(
          width: 220,
          child: TextField(
            controller: searchController,
            onChanged: onSearchChanged,
            decoration: const InputDecoration(
              hintText: 'Search tasks…',
              prefixIcon: Icon(Icons.search_rounded, size: 17),
            ),
          ),
        ),
        _FilterDropdown(
          label: 'Status',
          value: statusFilter,
          items: {for (final s in kTaskStatuses) s: taskStatusLabel(s)},
          onChanged: onStatusFilterChanged,
        ),
        _FilterDropdown(
          label: 'Priority',
          value: priorityFilter,
          items: {for (final pr in kPriorities) pr: priorityLabel(pr)},
          onChanged: onPriorityFilterChanged,
        ),
        _FilterDropdown(
          label: 'Deadline',
          value: deadlineFilter,
          items: {for (final d in kDeadlineFilters) d: deadlineFilterLabel(d)},
          onChanged: onDeadlineFilterChanged,
        ),
        if (members.length > 1)
          _FilterDropdown(
            label: 'Assignee',
            value: validAssignee,
            items: {for (final m in members) m.userId: m.displayName},
            onChanged: onAssigneeFilterChanged,
          ),
        if (projects.isNotEmpty)
          _FilterDropdown(
            label: 'Project',
            value: validProject,
            items: {for (final pr in projects) pr.id: pr.name},
            onChanged: onProjectFilterChanged,
          ),
        if (tags.isNotEmpty)
          _FilterDropdown(
            label: 'Tag',
            value: validTag,
            items: {for (final t in tags) t.id: '#${t.name}'},
            onChanged: onTagFilterChanged,
          ),
        Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(TaskspaceTheme.controlRadius),
            border: Border.all(color: p.border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: sortBy,
              isDense: true,
              borderRadius: BorderRadius.circular(TaskspaceTheme.cardRadius),
              icon: Icon(Icons.sort_rounded, size: 16, color: p.textSecondary),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: p.textPrimary,
                fontWeight: FontWeight.w500,
              ),
              items: kTaskSortOptions
                  .map(
                    (s) => DropdownMenuItem<String>(
                      value: s,
                      child: Text(taskSortLabel(s)),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) onSortChanged(v);
              },
            ),
          ),
        ),
        if (hasFilters) ...[
          OutlinedButton.icon(
            onPressed: onSaveView,
            icon: const Icon(Icons.bookmark_add_outlined, size: 16),
            label: const Text('Save view'),
          ),
          TextButton(onPressed: onClearFilters, child: const Text('Clear')),
        ],
        if (showAddButton)
          FilledButton.icon(
            onPressed: onNewTask,
            icon: const Icon(Icons.add_rounded, size: 17),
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
    final p = context.palette;
    final active = value != null;
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: active ? p.subtleSurface : p.surface,
        borderRadius: BorderRadius.circular(TaskspaceTheme.controlRadius),
        border: Border.all(color: active ? p.borderStrong : p.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String?>(
          value: value,
          isDense: true,
          borderRadius: BorderRadius.circular(TaskspaceTheme.cardRadius),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: active ? p.textPrimary : p.textSecondary,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
          ),
          hint: Text(label, style: Theme.of(context).textTheme.bodySmall),
          items: [
            DropdownMenuItem<String?>(value: null, child: Text('All $label')),
            ...items.entries.map(
              (e) => DropdownMenuItem<String?>(
                value: e.key,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 160),
                  child: Text(e.value, overflow: TextOverflow.ellipsis),
                ),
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
    required this.canToggleComplete,
    required this.onToggleComplete,
    required this.onOpenDetail,
    required this.onEdit,
    required this.onDuplicate,
    required this.onDelete,
  });

  final List<TaskRecord> items;
  final bool showProject;
  final bool canToggleComplete;
  final ValueChanged<TaskRecord> onToggleComplete;
  final ValueChanged<TaskRecord> onOpenDetail;
  final ValueChanged<TaskRecord> onEdit;
  final ValueChanged<TaskRecord> onDuplicate;
  final ValueChanged<TaskRecord> onDelete;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return FlatCard(
      padding: EdgeInsets.zero,
      child: ListView.separated(
        itemCount: items.length,
        separatorBuilder: (_, _) => Divider(height: 1, color: p.border),
        itemBuilder: (context, index) {
          final task = items[index];
          return _TaskTile(
            task: task,
            showProject: showProject,
            canToggleComplete: canToggleComplete,
            onToggleComplete: () => onToggleComplete(task),
            onOpenDetail: () => onOpenDetail(task),
            onEdit: () => onEdit(task),
            onDuplicate: () => onDuplicate(task),
            onDelete: () => onDelete(task),
          );
        },
      ),
    );
  }
}

class _TaskBoardView extends StatelessWidget {
  const _TaskBoardView({
    required this.items,
    required this.showProject,
    required this.onMoveStatus,
    required this.onAddInStatus,
    required this.onOpenDetail,
    required this.onEdit,
    required this.onDuplicate,
    required this.onDelete,
  });

  final List<TaskRecord> items;
  final bool showProject;
  final void Function(TaskRecord task, String newStatus) onMoveStatus;
  final ValueChanged<String> onAddInStatus;
  final ValueChanged<TaskRecord> onOpenDetail;
  final ValueChanged<TaskRecord> onEdit;
  final ValueChanged<TaskRecord> onDuplicate;
  final ValueChanged<TaskRecord> onDelete;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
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
            final colTone = taskStatusTone(p, status);
            return Container(
              width: 288,
              decoration: BoxDecoration(
                color: isHighlighted ? p.tint(p.accent) : p.subtleSurface,
                borderRadius: BorderRadius.circular(TaskspaceTheme.cardRadius),
                border: Border.all(
                  color: isHighlighted ? p.textPrimary : p.border,
                ),
              ),
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: colTone.foreground,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          taskStatusLabel(status).toUpperCase(),
                          style: TaskspaceTheme.eyebrowStyle(
                            context,
                            color: p.textSecondary,
                          ),
                        ),
                      ),
                      Text(
                        '${columnTasks.length}',
                        style: TaskspaceTheme.monoStyle(
                          context,
                          fontSize: 11.5,
                          color: p.textMuted,
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Add task to ${taskStatusLabel(status)}',
                        onPressed: () => onAddInStatus(status),
                        icon: const Icon(Icons.add_rounded, size: 17),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: columnTasks.isEmpty
                        ? Center(
                            child: Text(
                              'Drop tasks here',
                              style: Theme.of(context).textTheme.bodySmall,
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
                                onOpenDetail: () => onOpenDetail(task),
                                onEdit: () => onEdit(task),
                                onDuplicate: () => onDuplicate(task),
                                onDelete: () => onDelete(task),
                              );
                              return Draggable<TaskRecord>(
                                data: task,
                                feedback: Material(
                                  elevation: 2,
                                  borderRadius: BorderRadius.circular(
                                    TaskspaceTheme.cardRadius,
                                  ),
                                  child: SizedBox(width: 260, child: card),
                                ),
                                childWhenDragging: Opacity(
                                  opacity: 0.35,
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
    required this.onOpenDetail,
    required this.onEdit,
    required this.onDuplicate,
    required this.onDelete,
  });

  final TaskRecord task;
  final bool showProject;
  final VoidCallback onOpenDetail;
  final VoidCallback onEdit;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return FlatCard(
      onTap: onOpenDetail,
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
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
                    fontWeight: FontWeight.w500,
                    decoration: task.status == 'completed'
                        ? TextDecoration.lineThrough
                        : null,
                  ),
                ),
              ),
              PopupMenuButton<String>(
                padding: EdgeInsets.zero,
                iconSize: 17,
                tooltip: 'Task actions',
                onSelected: (action) {
                  if (action == 'edit') onEdit();
                  if (action == 'duplicate') onDuplicate();
                  if (action == 'delete') onDelete();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(value: 'duplicate', child: Text('Duplicate')),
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
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 5,
            children: [
              FlatPill(
                label: priorityLabel(task.priority),
                tone: priorityTone(p, task.priority),
              ),
              if (showProject && task.projectName != null)
                FlatPill(label: task.projectName!),
              if (task.dueAt != null)
                FlatPill(
                  label: MaterialLocalizations.of(
                    context,
                  ).formatShortDate(task.dueAt!),
                  tone: task.isOverdue ? p.errorTone : p.neutralTone,
                ),
              if (task.subtaskTotal > 0)
                FlatPill(
                  label: '${task.subtaskCompleted}/${task.subtaskTotal}',
                  icon: Icons.check_box_outlined,
                ),
              if (task.commentCount > 0)
                FlatPill(
                  label: '${task.commentCount}',
                  icon: Icons.chat_bubble_outline_rounded,
                ),
              for (var i = 0; i < task.tags.length; i++)
                FlatPill(
                  label: '#${task.tags[i].name}',
                  color: parseTagColor(task.tags[i].color, i),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TaskTableView extends StatelessWidget {
  const _TaskTableView({
    required this.items,
    required this.showProject,
    required this.canToggleComplete,
    required this.onToggleComplete,
    required this.onOpenDetail,
    required this.onStatusChanged,
  });

  final List<TaskRecord> items;
  final bool showProject;
  final bool canToggleComplete;
  final ValueChanged<TaskRecord> onToggleComplete;
  final ValueChanged<TaskRecord> onOpenDetail;
  final void Function(TaskRecord task, String newStatus) onStatusChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final localizations = MaterialLocalizations.of(context);
    return FlatCard(
      padding: EdgeInsets.zero,
      child: SingleChildScrollView(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            showCheckboxColumn: false,
            columns: [
              const DataColumn(label: Text('TASK')),
              const DataColumn(label: Text('STATUS')),
              const DataColumn(label: Text('PRIORITY')),
              if (showProject) const DataColumn(label: Text('PROJECT')),
              const DataColumn(label: Text('ASSIGNEES')),
              const DataColumn(label: Text('SUBTASKS')),
              const DataColumn(label: Text('DUE DATE')),
            ],
            rows: items.map((task) {
              return DataRow(
                onSelectChanged: (_) => onOpenDetail(task),
                cells: [
                  DataCell(
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 300),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: task.status == 'completed'
                                ? 'Mark as To Do'
                                : 'Mark as completed',
                            onPressed: canToggleComplete
                                ? () => onToggleComplete(task)
                                : null,
                            icon: Icon(
                              task.status == 'completed'
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              size: 18,
                              color: task.status == 'completed'
                                  ? p.positive
                                  : p.textMuted,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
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
                        ],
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
                  DataCell(
                    FlatPill(
                      label: priorityLabel(task.priority),
                      tone: priorityTone(p, task.priority),
                    ),
                  ),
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
                      task.subtaskTotal == 0
                          ? '—'
                          : '${task.subtaskCompleted}/${task.subtaskTotal}',
                      style: TaskspaceTheme.monoStyle(
                        context,
                        fontSize: 12,
                        color: p.textSecondary,
                      ),
                    ),
                  ),
                  DataCell(
                    Text(
                      task.dueAt == null
                          ? '—'
                          : localizations.formatMediumDate(task.dueAt!),
                      style: TaskspaceTheme.monoStyle(
                        context,
                        fontSize: 12,
                        fontWeight: task.isOverdue
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: task.isOverdue ? p.negative : p.textSecondary,
                      ),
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
    required this.canToggleComplete,
    required this.onToggleComplete,
    required this.onOpenDetail,
    required this.onEdit,
    required this.onDuplicate,
    required this.onDelete,
  });

  final TaskRecord task;
  final bool showProject;
  final bool canToggleComplete;
  final VoidCallback onToggleComplete;
  final VoidCallback onOpenDetail;
  final VoidCallback onEdit;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: onOpenDetail,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: task.status == 'completed'
                  ? 'Mark as To Do'
                  : 'Mark as completed',
              onPressed: canToggleComplete ? onToggleComplete : null,
              icon: Icon(
                task.status == 'completed'
                    ? Icons.check_circle_rounded
                    : task.status == 'in_progress'
                    ? Icons.play_circle_outline_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 19,
                color: task.status == 'completed' ? p.positive : p.textMuted,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.title,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                      decoration: task.status == 'completed'
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                  if (task.description.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      task.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 5,
                    children: [
                      FlatPill(
                        label: taskStatusLabel(task.status),
                        tone: taskStatusTone(p, task.status),
                      ),
                      FlatPill(
                        label: priorityLabel(task.priority),
                        tone: priorityTone(p, task.priority),
                      ),
                      if (showProject && task.projectName != null)
                        FlatPill(label: task.projectName!),
                      if (task.assigneeNames.isNotEmpty)
                        FlatPill(label: task.assigneeNames.join(', ')),
                      if (task.dueAt != null)
                        FlatPill(
                          label:
                              'Due ${MaterialLocalizations.of(context).formatMediumDate(task.dueAt!)}',
                          tone: task.isOverdue ? p.errorTone : p.neutralTone,
                        ),
                      if (task.subtaskTotal > 0)
                        FlatPill(
                          label:
                              '${task.subtaskCompleted}/${task.subtaskTotal}',
                          icon: Icons.check_box_outlined,
                        ),
                      if (task.commentCount > 0)
                        FlatPill(
                          label: '${task.commentCount}',
                          icon: Icons.chat_bubble_outline_rounded,
                        ),
                      for (var i = 0; i < task.tags.length; i++)
                        FlatPill(
                          label: '#${task.tags[i].name}',
                          color: parseTagColor(task.tags[i].color, i),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'Task actions',
              onSelected: (action) {
                if (action == 'detail') onOpenDetail();
                if (action == 'edit') onEdit();
                if (action == 'duplicate') onDuplicate();
                if (action == 'delete') onDelete();
              },
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'detail', child: Text('View details')),
                PopupMenuItem(value: 'edit', child: Text('Edit task')),
                PopupMenuItem(
                  value: 'duplicate',
                  child: Text('Duplicate task'),
                ),
                PopupMenuItem(value: 'delete', child: Text('Delete task')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyTasks extends StatelessWidget {
  const _EmptyTasks({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: FlatCard(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const FlatIconBadge(icon: Icons.inbox_outlined),
              const SizedBox(height: 14),
              Text(
                'No tasks yet',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                'Add a task to track work, assignees, and deadlines in this workspace.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: onCreate,
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('New task'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
