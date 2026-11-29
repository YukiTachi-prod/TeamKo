import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/local_database.dart';
import 'flat_components.dart';
import 'project_editor_dialog.dart';
import 'task_list_page.dart';
import 'theme.dart';

class ProjectDetailPage extends ConsumerWidget {
  const ProjectDetailPage({required this.projectId, super.key});

  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projectAsync = ref.watch(projectByIdProvider(projectId));
    final p = context.palette;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1220),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
              child: projectAsync.when(
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (_, _) => Center(
                  child: TextButton(
                    onPressed: () =>
                        ref.invalidate(projectByIdProvider(projectId)),
                    child: const Text('Could not load project. Try again'),
                  ),
                ),
                data: (project) {
                  if (project == null) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('Project not found.'),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: () => context.go('/projects'),
                            child: const Text('Back to projects'),
                          ),
                        ],
                      ),
                    );
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          TextButton.icon(
                            onPressed: () => context.go('/projects'),
                            icon: const Icon(
                              Icons.arrow_back_rounded,
                              size: 17,
                            ),
                            label: const Text('Projects'),
                          ),
                          Text(
                            '/ ${project.name}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      FlatCard(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                FlatIconBadge(
                                  icon: projectIconData(project.icon),
                                  color: p.accent,
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        project.name,
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleLarge,
                                      ),
                                      if (project.description.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          project.description,
                                          style: Theme.of(
                                            context,
                                          ).textTheme.bodySmall,
                                        ),
                                      ],
                                      const SizedBox(height: 10),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 6,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          FlatPill(
                                            label: projectStatusLabel(
                                              project.status,
                                            ),
                                            color: projectStatusColor(
                                              p,
                                              project.status,
                                            ),
                                          ),
                                          FlatPill(
                                            label:
                                                '${priorityLabel(project.priority)} priority',
                                            color: priorityColor(
                                              p,
                                              project.priority,
                                            ),
                                          ),
                                          if (project.dueAt != null)
                                            FlatPill(
                                              label:
                                                  'Due ${MaterialLocalizations.of(context).formatMediumDate(project.dueAt!)}',
                                            ),
                                          Text(
                                            '${project.completedTasks}/${project.totalTasks} tasks completed',
                                            style: Theme.of(
                                              context,
                                            ).textTheme.labelSmall,
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => showDialog<void>(
                                    context: context,
                                    builder: (_) => ProjectEditorDialog(
                                      project: project,
                                      onSaved: () =>
                                          invalidateWorkspaceData(ref),
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 17,
                                  ),
                                  label: const Text('Edit'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: LinearProgressIndicator(
                                value: project.progress,
                                minHeight: 6,
                                color: p.accent,
                                backgroundColor: p.subtleSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Expanded(
                        child: TaskWorkspaceView(
                          assignedToMe: false,
                          projectId: project.id,
                          showHeader: false,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
