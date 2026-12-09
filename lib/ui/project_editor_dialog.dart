import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/local_database.dart';
import 'flat_components.dart';
import 'theme.dart';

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

/// Opens the project editor in a left-sided sheet occupying at least 2/3 of the screen.
Future<void> showProjectEditorSheet(
  BuildContext context, {
  ProjectRecord? project,
  required VoidCallback onSaved,
}) {
  return showLeftSideSheet<void>(
    context: context,
    barrierLabel: project == null
        ? 'Close new project form'
        : 'Close edit project form',
    builder: (_) => ProjectEditorDialog(project: project, onSaved: onSaved),
  );
}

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
    final p = context.palette;
    final isEditing = widget.project != null;
    final localizations = MaterialLocalizations.of(context);

    return LeftSheetScaffold(
      eyebrow: isEditing ? 'PROJECT EDITOR' : 'NEW PROJECT',
      title: isEditing ? 'Edit project' : 'Create project',
      subtitle: 'Organize related tasks, milestones, and target deadlines.',
      body: Form(
        key: _formKey,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final twoColumn = constraints.maxWidth >= 660;

            final primarySection = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const EyebrowText('IDENTITY'),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _nameController,
                  autofocus: !isEditing,
                  maxLength: 120,
                  decoration: const InputDecoration(
                    labelText: 'Project name',
                    hintText: 'e.g. Chapter 3 Prototype',
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Enter a project name.';
                    }
                    return null;
                  },
                  onFieldSubmitted: (_) => _save(),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _descriptionController,
                  maxLines: 5,
                  minLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    hintText: 'Brief scope and objectives…',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 20),
                const EyebrowText('ICON'),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: kProjectIconMap.entries.map((entry) {
                    final selected = _icon == entry.key;
                    return InkWell(
                      borderRadius: BorderRadius.circular(
                        TaskspaceTheme.controlRadius,
                      ),
                      onTap: () => setState(() => _icon = entry.key),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: selected ? p.accent : p.subtleSurface,
                          borderRadius: BorderRadius.circular(
                            TaskspaceTheme.controlRadius,
                          ),
                          border: Border.all(
                            color: selected ? p.accent : p.border,
                            width: 1,
                          ),
                        ),
                        child: Icon(
                          entry.value,
                          size: 18,
                          color: selected
                              ? p.accentForeground
                              : p.textSecondary,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            );

            final propertiesSection = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const EyebrowText('CLASSIFICATION'),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _status,
                  decoration: const InputDecoration(labelText: 'Status'),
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
                const SizedBox(height: 20),
                const EyebrowText('TIMELINE'),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _pickDate(isStart: true),
                      icon: const Icon(Icons.play_arrow_outlined, size: 16),
                      label: Text(
                        _startsAt == null
                            ? 'Start date'
                            : 'Starts ${localizations.formatMediumDate(_startsAt!)}',
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _pickDate(isStart: false),
                      icon: const Icon(Icons.event_outlined, size: 16),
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
            );

            if (twoColumn) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    flex: 6,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: primarySection,
                    ),
                  ),
                  VerticalDivider(width: 1, color: p.border),
                  Expanded(
                    flex: 4,
                    child: Container(
                      color: p.background,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: propertiesSection,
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
                  primarySection,
                  const SizedBox(height: 24),
                  Divider(height: 1, color: p.border),
                  const SizedBox(height: 24),
                  propertiesSection,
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
      ),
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
