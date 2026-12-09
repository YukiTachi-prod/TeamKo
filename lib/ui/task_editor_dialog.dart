import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/local_database.dart';
import 'flat_components.dart';
import 'theme.dart';

/// Opens the task editor in a left-sided sheet occupying at least 2/3 of the screen.
Future<void> showTaskEditorSheet(
  BuildContext context, {
  TaskRecord? task,
  String? initialProjectId,
  String? initialStatus,
  DateTime? initialDueAt,
  required VoidCallback onSaved,
}) {
  return showLeftSideSheet<void>(
    context: context,
    barrierLabel: task == null ? 'Close new task form' : 'Close edit task form',
    builder: (_) => TaskEditorDialog(
      task: task,
      initialProjectId: initialProjectId,
      initialStatus: initialStatus,
      initialDueAt: initialDueAt,
      onSaved: onSaved,
    ),
  );
}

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
  final _newTagController = TextEditingController();
  late String _status = widget.task?.status ?? widget.initialStatus ?? 'todo';
  late String _priority = widget.task?.priority ?? 'normal';
  String? _projectId;
  DateTime? _dueAt;
  Set<String>? _selectedAssigneeIds;
  late Set<String> _selectedTagIds;
  bool _saving = false;
  bool _addingTag = false;
  bool _showInlineTagForm = false;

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
    _newTagController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isEditing = widget.task != null;
    final projectsAsync = ref.watch(projectsProvider(false));
    final membersAsync = ref.watch(membersProvider);
    final tagsAsync = ref.watch(tagsProvider);

    final projects = projectsAsync.asData?.value ?? const <ProjectRecord>[];
    final validProjectId = projects.any((pr) => pr.id == _projectId)
        ? _projectId
        : null;
    final members = membersAsync.asData?.value ?? const <MemberRecord>[];
    final tags = tagsAsync.asData?.value ?? const <TagRecord>[];
    final selectedAssignees =
        _selectedAssigneeIds ??
        (members.isNotEmpty ? {members.first.userId} : <String>{});

    return LeftSheetScaffold(
      eyebrow: isEditing ? 'TASK EDITOR' : 'NEW TASK',
      title: isEditing ? 'Edit task' : 'Create task',
      subtitle: isEditing
          ? 'Update task details, assignments, schedule, and tags.'
          : 'Define scope, assign teammates, and set a target deadline.',
      body: Form(
        key: _formKey,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final twoColumn = constraints.maxWidth >= 680;
            final primaryFields = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const EyebrowText('DETAILS'),
                const SizedBox(height: 12),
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
                const SizedBox(height: 14),
                TextFormField(
                  controller: _descriptionController,
                  maxLines: 6,
                  minLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    hintText: 'Context, deliverables, or acceptance notes…',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    const EyebrowText('TAGS'),
                    const Spacer(),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () => setState(
                        () => _showInlineTagForm = !_showInlineTagForm,
                      ),
                      icon: Icon(
                        _showInlineTagForm
                            ? Icons.close_rounded
                            : Icons.add_rounded,
                        size: 15,
                      ),
                      label: Text(_showInlineTagForm ? 'Close' : 'New tag'),
                    ),
                  ],
                ),
                if (_showInlineTagForm) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _newTagController,
                          enabled: !_addingTag,
                          maxLength: 40,
                          decoration: const InputDecoration(
                            hintText: 'e.g. research, chapter-1, review',
                            counterText: '',
                          ),
                          onSubmitted: (_) => _createInlineTag(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: _addingTag ? null : _createInlineTag,
                        child: Text(_addingTag ? 'Adding…' : 'Add tag'),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                if (tags.isNotEmpty)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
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
                    'No tags yet. Create one to categorize tasks.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
            );

            final metaFields = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const EyebrowText('PROPERTIES'),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _status,
                  decoration: const InputDecoration(labelText: 'Status'),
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
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _priority,
                  decoration: const InputDecoration(labelText: 'Priority'),
                  items: kPriorities
                      .map(
                        (pr) => DropdownMenuItem(
                          value: pr,
                          child: Text(priorityLabel(pr)),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => setState(() => _priority = value!),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String?>(
                  initialValue: validProjectId,
                  decoration: const InputDecoration(labelText: 'Project'),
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
                const SizedBox(height: 18),
                const EyebrowText('SCHEDULE'),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _selectDueDate,
                      icon: const Icon(Icons.calendar_today_outlined, size: 16),
                      label: Text(
                        _dueAt == null
                            ? 'Set due date'
                            : 'Due ${MaterialLocalizations.of(context).formatMediumDate(_dueAt!)}',
                      ),
                    ),
                    if (_dueAt != null)
                      TextButton(
                        onPressed: () => setState(() => _dueAt = null),
                        child: const Text('Clear date'),
                      ),
                  ],
                ),
                if (members.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  const EyebrowText('ASSIGNEES'),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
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
                      child: primaryFields,
                    ),
                  ),
                  VerticalDivider(width: 1, color: p.border),
                  Expanded(
                    flex: 4,
                    child: Container(
                      color: p.background,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: metaFields,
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
                  primaryFields,
                  const SizedBox(height: 24),
                  Divider(height: 1, color: p.border),
                  const SizedBox(height: 24),
                  metaFields,
                ],
              ),
            );
          },
        ),
      ),
      footer: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          OutlinedButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          const SizedBox(width: 10),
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
      ),
    );
  }

  Future<void> _createInlineTag() async {
    final name = _newTagController.text.trim();
    if (name.isEmpty) return;
    setState(() => _addingTag = true);
    try {
      final workspace = await ref.read(currentWorkspaceProvider.future);
      final existingCount = (ref.read(tagsProvider).asData?.value ?? const [])
          .length;
      final color = kTagColorHexes[existingCount % kTagColorHexes.length];
      final created = await ref
          .read(localDatabaseProvider)
          .createTag(workspaceId: workspace.id, name: name, color: color);
      ref.invalidate(tagsProvider);
      if (mounted) {
        setState(() {
          _selectedTagIds.add(created.id);
          _newTagController.clear();
          _showInlineTagForm = false;
        });
      }
    } finally {
      if (mounted) setState(() => _addingTag = false);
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
