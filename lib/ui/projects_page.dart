import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/local_database.dart';
import 'flat_components.dart';
import 'project_editor_dialog.dart';
import 'theme.dart';

class ProjectsPage extends ConsumerStatefulWidget {
  const ProjectsPage({super.key});

  @override
  ConsumerState<ProjectsPage> createState() => _ProjectsPageState();
}

class _ProjectsPageState extends ConsumerState<ProjectsPage> {
  bool _showArchived = false;

  @override
  Widget build(BuildContext context) {
    final projectsAsync = ref.watch(projectsProvider(_showArchived));

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: TaskspaceTheme.maxContainerWidth,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 16,
                    runSpacing: 12,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const EyebrowText('WORKSPACE'),
                          const SizedBox(height: 6),
                          Text(
                            'Projects',
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Group related tasks, deadlines, and progress.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FilterChip(
                            selected: _showArchived,
                            label: const Text('Show archived'),
                            onSelected: (value) =>
                                setState(() => _showArchived = value),
                          ),
                          const SizedBox(width: 10),
                          FilledButton.icon(
                            onPressed: () => _openEditor(context),
                            icon: const Icon(Icons.add_rounded, size: 17),
                            label: const Text('New project'),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Expanded(
                    child: projectsAsync.when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (_, _) => Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('Could not load projects.'),
                            TextButton(
                              onPressed: () => ref.invalidate(
                                projectsProvider(_showArchived),
                              ),
                              child: const Text('Try again'),
                            ),
                          ],
                        ),
                      ),
                      data: (projects) {
                        if (projects.isEmpty) {
                          return _EmptyProjects(
                            onCreate: () => _openEditor(context),
                          );
                        }
                        return LayoutBuilder(
                          builder: (context, constraints) {
                            final columns = constraints.maxWidth >= 820 ? 2 : 1;
                            return GridView.builder(
                              itemCount: projects.length,
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: columns,
                                    mainAxisSpacing: 14,
                                    crossAxisSpacing: 14,
                                    mainAxisExtent: 196,
                                  ),
                              itemBuilder: (context, index) {
                                final project = projects[index];
                                return _ProjectCard(
                                  project: project,
                                  onTap: () =>
                                      context.go('/projects/${project.id}'),
                                  onEdit: () => _openEditor(context, project),
                                  onToggleArchive: () =>
                                      _toggleArchive(project),
                                  onDelete: () => _deleteProject(project),
                                );
                              },
                            );
                          },
                        );
                      },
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
    BuildContext context, [
    ProjectRecord? project,
  ]) async {
    await showProjectEditorSheet(
      context,
      project: project,
      onSaved: () => invalidateWorkspaceData(ref),
    );
  }

  Future<void> _toggleArchive(ProjectRecord project) async {
    final nextStatus = project.status == 'archived' ? 'active' : 'archived';
    await ref
        .read(localDatabaseProvider)
        .setProjectStatus(project.id, nextStatus);
    invalidateWorkspaceData(ref);
  }

  Future<void> _deleteProject(ProjectRecord project) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete project?'),
        content: Text(
          '“${project.name}” will be deleted. Its tasks will remain in your workspace without a project.',
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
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
    if (confirmed != true) return;
    await ref.read(localDatabaseProvider).deleteProject(project.id);
    invalidateWorkspaceData(ref);
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({
    required this.project,
    required this.onTap,
    required this.onEdit,
    required this.onToggleArchive,
    required this.onDelete,
  });

  final ProjectRecord project;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onToggleArchive;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isArchived = project.status == 'archived';

    return FlatCard(
      onTap: onTap,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              FlatIconBadge(icon: projectIconData(project.icon)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  project.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Project actions',
                onSelected: (action) {
                  if (action == 'edit') onEdit();
                  if (action == 'archive') onToggleArchive();
                  if (action == 'delete') onDelete();
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(
                    value: 'archive',
                    child: Text(isArchived ? 'Restore' : 'Archive'),
                  ),
                  const PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: Text(
              project.description.isEmpty
                  ? 'No description yet.'
                  : project.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              FlatPill(
                label: projectStatusLabel(project.status),
                tone: projectStatusTone(p, project.status),
              ),
              FlatPill(
                label: priorityLabel(project.priority),
                tone: priorityTone(p, project.priority),
              ),
              if (project.dueAt != null)
                FlatPill(
                  label:
                      'Due ${MaterialLocalizations.of(context).formatMediumDate(project.dueAt!)}',
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: project.progress,
                    minHeight: 4,
                    color: isArchived ? p.textMuted : p.accent,
                    backgroundColor: p.subtleSurface,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${project.completedTasks}/${project.totalTasks}',
                style: TaskspaceTheme.monoStyle(
                  context,
                  fontSize: 11.5,
                  color: p.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptyProjects extends StatelessWidget {
  const _EmptyProjects({required this.onCreate});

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
              const FlatIconBadge(icon: Icons.folder_open_rounded),
              const SizedBox(height: 14),
              Text(
                'No projects yet',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                'Create a project to group related tasks and deadlines.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: onCreate,
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('New project'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
