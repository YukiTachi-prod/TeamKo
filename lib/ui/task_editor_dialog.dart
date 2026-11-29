import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/local_database.dart';

class TaskEditorDialog extends ConsumerStatefulWidget {
  const TaskEditorDialog({
    this.task,
    this.initialProjectId,
    this.initialStatus,
    this.initialDueAt,
    required this.onSaved,
    super.key,
  });

  final TaskRecord? task;
  final String? initialProjectId;
  final String? initialStatus;
  final DateTime? initialDueAt;
  final VoidCallback onSaved;

  @override
  ConsumerState<TaskEditorDialog> createState() => _TaskEditorDialogState();
}

class _TaskEditorDialogState extends ConsumerState<TaskEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _titleController = TextEditingController(
    text: widget.task?.title ?? '',
  );
  late final _descriptionController = TextEditingController(
    text: widget.task?.description ?? '',
  );
  late String _status = widget.task?.status ?? widget.initialStatus ?? 'todo';
  late String _priority = widget.task?.priority ?? 'normal';
  String? _projectId;
  DateTime? _dueAt;
  Set<String>? _selectedAssigneeIds;
  late Set<String> _selectedTagIds;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _dueAt = widget.task?.dueAt ?? widget.initialDueAt;
    _projectId = widget.task?.projectId ?? widget.initialProjectId;
    if (widget.task != null) {
      _selectedAssigneeIds = widget.task!.assigneeIds.toSet();
      _selectedTagIds = widget.task!.tags.map((t) => t.id).toSet();
    } else {
      _selectedTagIds = <String>{};
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.task != null;
    final projectsAsync = ref.watch(projectsProvider(false));
    final membersAsync = ref.watch(membersProvider);
    final tagsAsync = ref.watch(tagsProvider);
    final colors = Theme.of(context).colorScheme;

    final projects = projectsAsync.asData?.value ?? const <ProjectRecord>[];
    final validProjectId = projects.any((p) => p.id == _projectId)
        ? _projectId
        : null;
    final members = membersAsync.asData?.value ?? const <MemberRecord>[];
    final tags = tagsAsync.asData?.value ?? const <TagRecord>[];
    final selectedAssignees =
        _selectedAssigneeIds ??
        (members.isNotEmpty ? {members.first.userId} : <String>{});

    return AlertDialog(
      title: Text(isEditing ? 'Edit task' : 'New task'),
      content: SizedBox(
        width: 490,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _titleController,
                  autofocus: !isEditing,
                  maxLength: 200,
                  decoration: const InputDecoration(
                    labelText: 'Task name',
                    hintText: 'What needs to get done?',
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Enter a task name.';
                    }
                    return null;
                  },
                  onFieldSubmitted: (_) => _save(selectedAssignees),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _descriptionController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _status,
                        decoration: const InputDecoration(
                          labelText: 'Status',
                        ),
                        items: kTaskStatuses
                            .map(
                              (s) => DropdownMenuItem(
                                value: s,
                                child: Text(taskStatusLabel(s)),
                              ),
                            )
                            .toList(),
                        onChanged: (value) => setState(() => _status = value!),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _priority,
                        decoration: const InputDecoration(
                          labelText: 'Priority',
                        ),
                        items: kPriorities
                            .map(
                              (p) => DropdownMenuItem(
                                value: p,
                                child: Text(priorityLabel(p)),
                              ),
                            )
                            .toList(),
                        onChanged: (value) =>
                            setState(() => _priority = value!),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String?>(
                  initialValue: validProjectId,
                  decoration: const InputDecoration(
                    labelText: 'Project',
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('No project'),
                    ),
                    ...projects.map(
                      (project) => DropdownMenuItem<String?>(
                        value: project.id,
                        child: Text(
                          project.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (value) => setState(() => _projectId = value),
                ),
                if (members.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(
                    'Assignees',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: members.map((member) {
                      final isSelected = selectedAssignees.contains(
                        member.userId,
                      );
                      return FilterChip(
                        selected: isSelected,
                        label: Text(member.displayName),
                        onSelected: (selected) {
                          setState(() {
                            final next = Set<String>.from(selectedAssignees);
                            if (selected) {
                              next.add(member.userId);
                            } else {
                              next.remove(member.userId);
                            }
                            _selectedAssigneeIds = next;
                          });
                        },
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    Text(
                      'Tags',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: _createTag,
                      icon: const Icon(Icons.add_rounded, size: 16),
                      label: const Text('New tag'),
                    ),
                  ],
                ),
                if (tags.isNotEmpty)
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: tags.map((tag) {
                      final isSelected = _selectedTagIds.contains(tag.id);
                      return FilterChip(
                        selected: isSelected,
                        label: Text('#${tag.name}'),
                        onSelected: (selected) {
                          setState(() {
                            if (selected) {
                              _selectedTagIds.add(tag.id);
                            } else {
                              _selectedTagIds.remove(tag.id);
                            }
                          });
                        },
                      );
                    }).toList(),
                  )
                else
                  Text(
                    'No tags yet.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                const SizedBox(height: 14),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: _selectDueDate,
                    icon: const Icon(Icons.calendar_today_outlined, size: 17),
                    label: Text(
                      _dueAt == null
                          ? 'Set due date'
                          : 'Due ${MaterialLocalizations.of(context).formatMediumDate(_dueAt!)}',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        if (_dueAt != null)
          TextButton(
            onPressed: () => setState(() => _dueAt = null),
            child: const Text('Clear date'),
          ),
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : () => _save(selectedAssignees),
          child: Text(
            _saving
                ? 'Saving…'
                : isEditing
                ? 'Save changes'
                : 'Create task',
          ),
        ),
      ],
    );
  }

  Future<void> _createTag() async {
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
            hintText: 'e.g. research, chapter-1, review',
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
            child: const Text('Add'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.trim().isEmpty) return;
    final workspace = await ref.read(currentWorkspaceProvider.future);
    final existingCount = (ref.read(tagsProvider).asData?.value ?? const [])
        .length;
    final color = kTagColorHexes[existingCount % kTagColorHexes.length];
    final created = await ref
        .read(localDatabaseProvider)
        .createTag(workspaceId: workspace.id, name: name, color: color);
    ref.invalidate(tagsProvider);
    if (mounted) {
      setState(() => _selectedTagIds.add(created.id));
    }
  }

  Future<void> _selectDueDate() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _dueAt ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 10),
    );
    if (date != null) setState(() => _dueAt = date);
  }

  Future<void> _save(Set<String> assigneeIds) async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final database = ref.read(localDatabaseProvider);
      final task = widget.task;
      if (task == null) {
        final workspace = await ref.read(currentWorkspaceProvider.future);
        await database.createTask(
          workspaceId: workspace.id,
          projectId: _projectId,
          title: _titleController.text,
          description: _descriptionController.text,
          status: _status,
          priority: _priority,
          dueAt: _dueAt,
          assigneeIds: assigneeIds.toList(),
          tagIds: _selectedTagIds.toList(),
        );
      } else {
        await database.updateTask(
          id: task.id,
          projectId: _projectId,
          updateProject: true,
          title: _titleController.text,
          description: _descriptionController.text,
          status: _status,
          priority: _priority,
          dueAt: _dueAt,
          assigneeIds: assigneeIds.toList(),
          tagIds: _selectedTagIds.toList(),
        );
      }
      widget.onSaved();
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not save task: $error')));
        setState(() => _saving = false);
      }
    }
  }
}
