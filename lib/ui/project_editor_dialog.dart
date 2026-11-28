import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/local_database.dart';

const kProjectIconMap = <String, IconData>{
  'folder': Icons.folder_outlined,
  'school': Icons.school_outlined,
  'science': Icons.science_outlined,
  'code': Icons.code_rounded,
  'book': Icons.menu_book_outlined,
  'flag': Icons.flag_outlined,
  'layers': Icons.layers_outlined,
  'rocket': Icons.rocket_launch_outlined,
};

IconData projectIconData(String? key) =>
    kProjectIconMap[key] ?? Icons.folder_outlined;

class ProjectEditorDialog extends ConsumerStatefulWidget {
  const ProjectEditorDialog({this.project, required this.onSaved, super.key});

  final ProjectRecord? project;
  final VoidCallback onSaved;

  @override
  ConsumerState<ProjectEditorDialog> createState() =>
      _ProjectEditorDialogState();
}

class _ProjectEditorDialogState extends ConsumerState<ProjectEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _nameController = TextEditingController(
    text: widget.project?.name ?? '',
  );
  late final _descriptionController = TextEditingController(
    text: widget.project?.description ?? '',
  );
  late String _icon = widget.project?.icon ?? 'folder';
  late String _status = widget.project?.status ?? 'active';
  late String _priority = widget.project?.priority ?? 'normal';
  DateTime? _startsAt;
  DateTime? _dueAt;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _startsAt = widget.project?.startsAt;
    _dueAt = widget.project?.dueAt;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.project != null;
    final colors = Theme.of(context).colorScheme;
    final localizations = MaterialLocalizations.of(context);

    return AlertDialog(
      title: Text(isEditing ? 'Edit project' : 'New project'),
      content: SizedBox(
        width: 480,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _nameController,
                  autofocus: !isEditing,
                  maxLength: 120,
                  decoration: const InputDecoration(
                    labelText: 'Project name',
                    hintText: 'e.g. Chapter 3 Prototype',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Enter a project name.';
                    }
                    return null;
                  },
                  onFieldSubmitted: (_) => _save(),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _descriptionController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Icon',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: kProjectIconMap.entries.map((entry) {
                    final selected = _icon == entry.key;
                    return InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => setState(() => _icon = entry.key),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: selected
                              ? colors.primaryContainer
                              : colors.surfaceContainerHighest.withValues(
                                  alpha: 0.5,
                                ),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: selected
                                ? colors.primary
                                : Colors.transparent,
                          ),
                        ),
                        child: Icon(
                          entry.value,
                          size: 20,
                          color: selected
                              ? colors.onPrimaryContainer
                              : colors.onSurfaceVariant,
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _status,
                        decoration: const InputDecoration(
                          labelText: 'Status',
                          border: OutlineInputBorder(),
                        ),
                        items: kProjectStatuses
                            .map(
                              (s) => DropdownMenuItem(
                                value: s,
                                child: Text(projectStatusLabel(s)),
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
                          border: OutlineInputBorder(),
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
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _pickDate(isStart: true),
                      icon: const Icon(Icons.play_arrow_outlined, size: 17),
                      label: Text(
                        _startsAt == null
                            ? 'Start date'
                            : 'Starts ${localizations.formatMediumDate(_startsAt!)}',
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _pickDate(isStart: false),
                      icon: const Icon(Icons.event_outlined, size: 17),
                      label: Text(
                        _dueAt == null
                            ? 'Deadline'
                            : 'Due ${localizations.formatMediumDate(_dueAt!)}',
                      ),
                    ),
                    if (_startsAt != null || _dueAt != null)
                      TextButton(
                        onPressed: () => setState(() {
                          _startsAt = null;
                          _dueAt = null;
                        }),
                        child: const Text('Clear dates'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(
            _saving
                ? 'Saving…'
                : isEditing
                ? 'Save changes'
                : 'Create project',
          ),
        ),
      ],
    );
  }

  Future<void> _pickDate({required bool isStart}) async {
    final now = DateTime.now();
    final initial = (isStart ? _startsAt : _dueAt) ?? now;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 10),
    );
    if (date == null) return;
    setState(() {
      if (isStart) {
        _startsAt = date;
      } else {
        _dueAt = date;
      }
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final db = ref.read(localDatabaseProvider);
      final existing = widget.project;
      if (existing == null) {
        final workspace = await ref.read(currentWorkspaceProvider.future);
        await db.createProject(
          workspaceId: workspace.id,
          name: _nameController.text,
          description: _descriptionController.text,
          icon: _icon,
          status: _status,
          priority: _priority,
          startsAt: _startsAt,
          dueAt: _dueAt,
        );
      } else {
        await db.updateProject(
          id: existing.id,
          name: _nameController.text,
          description: _descriptionController.text,
          icon: _icon,
          status: _status,
          priority: _priority,
          startsAt: _startsAt,
          dueAt: _dueAt,
        );
      }
      widget.onSaved();
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save project: $error')),
        );
        setState(() => _saving = false);
      }
    }
  }
}
