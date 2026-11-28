import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/local_database.dart';
import 'settings_panel.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({required this.child, super.key});

  final Widget child;

  static const _destinations = [
    _Destination('Home', '/', Icons.home_outlined),
    _Destination('My tasks', '/my-tasks', Icons.checklist_rounded),
    _Destination('Projects', '/projects', Icons.folder_outlined),
    _Destination('Calendar', '/calendar', Icons.calendar_month_outlined),
    _Destination('Members', '/members', Icons.group_outlined),
  ];

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  Widget build(BuildContext context) {
    final location = GoRouterState.of(context).uri.path;
    final currentWorkspace = ref.watch(currentWorkspaceProvider).asData?.value;

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 760;
        if (compact) {
          return Scaffold(
            key: _scaffoldKey,
            endDrawer: _settingsDrawer(constraints.maxWidth),
            appBar: AppBar(
              title: const _Brand(),
              actions: [
                TextButton.icon(
                  onPressed: () => _openWorkspacePicker(context),
                  icon: const Icon(Icons.workspaces_outline, size: 17),
                  label: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 130),
                    child: Text(
                      currentWorkspace?.name ?? 'Workspace',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Settings',
                  onPressed: _openSettings,
                  icon: const Icon(Icons.settings_outlined),
                ),
              ],
            ),
            body: widget.child,
            bottomNavigationBar: NavigationBar(
              selectedIndex: _selectedIndex(location),
              onDestinationSelected: (index) =>
                  context.go(AppShell._destinations[index].path),
              destinations: AppShell._destinations.map((destination) {
                return NavigationDestination(
                  icon: Icon(destination.icon),
                  label: destination.label,
                );
              }).toList(),
            ),
          );
        }

        return Scaffold(
          key: _scaffoldKey,
          endDrawer: _settingsDrawer(constraints.maxWidth),
          body: Row(
            children: [
              SizedBox(
                width: 248,
                child: _Sidebar(
                  location: location,
                  workspaceName:
                      currentWorkspace?.name ?? 'Personal Workspace',
                  workspaceKind: currentWorkspace?.kind ?? 'local',
                  onWorkspacePressed: () => _openWorkspacePicker(context),
                  onSettingsPressed: _openSettings,
                ),
              ),
              Expanded(child: widget.child),
            ],
          ),
        );
      },
    );
  }

  Widget _settingsDrawer(double availableWidth) => Drawer(
    width: availableWidth < 500 ? availableWidth * 0.94 : 440,
    child: const SettingsPanel(),
  );

  void _openSettings() => _scaffoldKey.currentState?.openEndDrawer();

  int _selectedIndex(String location) {
    final index = AppShell._destinations.indexWhere(
      (item) =>
          location == item.path ||
          (item.path != '/' && location.startsWith('${item.path}/')),
    );
    return index < 0 ? 0 : index;
  }

  Future<void> _openWorkspacePicker(BuildContext context) async {
    final workspaces = await ref.read(workspacesProvider.future);
    final active = await ref.read(currentWorkspaceProvider.future);
    if (!context.mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Workspaces'),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 280),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: workspaces.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (context, index) {
                    final ws = workspaces[index];
                    final isCurrent = ws.id == active.id;
                    return ListTile(
                      dense: true,
                      selected: isCurrent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      leading: Icon(
                        isCurrent
                            ? Icons.check_circle_rounded
                            : Icons.workspaces_outline,
                        size: 19,
                      ),
                      title: Text(
                        ws.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        ws.kind == 'shared' ? 'Shared workspace' : 'Local',
                      ),
                      onTap: () {
                        ref
                            .read(activeWorkspaceIdProvider.notifier)
                            .select(ws.id);
                        Navigator.of(dialogContext).pop();
                        if (GoRouterState.of(
                          this.context,
                        ).uri.path.startsWith('/projects/')) {
                          this.context.go('/projects');
                        }
                      },
                      trailing: PopupMenuButton<String>(
                        tooltip: 'Workspace actions',
                        onSelected: (action) async {
                          Navigator.of(dialogContext).pop();
                          if (action == 'rename') {
                            await _renameWorkspace(ws);
                          } else if (action == 'delete') {
                            await _deleteWorkspace(ws);
                          }
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(
                            value: 'rename',
                            child: Text('Rename'),
                          ),
                          if (workspaces.length > 1)
                            const PopupMenuItem(
                              value: 'delete',
                              child: Text('Delete'),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _createWorkspace();
            },
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('New workspace'),
          ),
        ],
      ),
    );
  }

  Future<void> _createWorkspace() async {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final created = await showDialog<WorkspaceRecord?>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New local workspace'),
        content: SizedBox(
          width: 380,
          child: Form(
            key: formKey,
            child: TextFormField(
              controller: controller,
              autofocus: true,
              maxLength: 100,
              decoration: const InputDecoration(
                labelText: 'Workspace name',
                hintText: 'e.g. Thesis Group A',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Enter a workspace name.';
                }
                return null;
              },
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              final ws = await ref
                  .read(localDatabaseProvider)
                  .createWorkspace(controller.text);
              if (context.mounted) Navigator.of(context).pop(ws);
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (created != null) {
      ref.invalidate(workspacesProvider);
      ref.read(activeWorkspaceIdProvider.notifier).select(created.id);
      if (mounted &&
          GoRouterState.of(context).uri.path.startsWith('/projects/')) {
        context.go('/projects');
      }
    }
  }

  Future<void> _renameWorkspace(WorkspaceRecord workspace) async {
    final controller = TextEditingController(text: workspace.name);
    final formKey = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rename workspace'),
        content: SizedBox(
          width: 380,
          child: Form(
            key: formKey,
            child: TextFormField(
              controller: controller,
              autofocus: true,
              maxLength: 100,
              decoration: const InputDecoration(
                labelText: 'Workspace name',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Enter a workspace name.';
                }
                return null;
              },
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              await ref
                  .read(localDatabaseProvider)
                  .renameWorkspace(workspace.id, controller.text);
              if (context.mounted) Navigator.of(context).pop(true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (saved == true) {
      invalidateWorkspaceData(ref);
    }
  }

  Future<void> _deleteWorkspace(WorkspaceRecord workspace) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete workspace?'),
        content: Text(
          '“${workspace.name}” will be removed from your workspace list.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(localDatabaseProvider).deleteWorkspace(workspace.id);
    if (ref.read(activeWorkspaceIdProvider) == workspace.id) {
      ref.read(activeWorkspaceIdProvider.notifier).select(null);
    }
    invalidateWorkspaceData(ref);
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.location,
    required this.workspaceName,
    required this.workspaceKind,
    required this.onWorkspacePressed,
    required this.onSettingsPressed,
  });

  final String location;
  final String workspaceName;
  final String workspaceKind;
  final VoidCallback onWorkspacePressed;
  final VoidCallback onSettingsPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      child: Container(
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border(
            right: BorderSide(color: Theme.of(context).dividerColor),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(8, 4, 8, 22),
              child: _Brand(),
            ),
            Material(
              color: colors.surface,
              shape: ContinuousRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: Theme.of(context).dividerColor),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                customBorder: ContinuousRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                onTap: onWorkspacePressed,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      const CircleAvatar(
                        radius: 14,
                        child: Icon(Icons.workspaces_outline, size: 16),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          workspaceName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const Icon(Icons.unfold_more, size: 18),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 22),
            for (final item in AppShell._destinations)
              _NavItem(
                label: item.label,
                icon: item.icon,
                selected:
                    location == item.path ||
                    (item.path != '/' && location.startsWith('${item.path}/')),
                onTap: () => context.go(item.path),
              ),
            const Spacer(),
            _NavItem(
              label: 'Settings',
              icon: Icons.settings_outlined,
              selected: false,
              onTap: onSettingsPressed,
            ),
            const SizedBox(height: 12),
            Text(
              workspaceKind == 'shared'
                  ? 'SHARED WORKSPACE'
                  : 'LOCAL WORKSPACE',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: colors.onSurfaceVariant,
                letterSpacing: 0.8,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: ListTile(
        dense: true,
        visualDensity: const VisualDensity(vertical: -1),
        shape: ContinuousRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        selected: selected,
        selectedTileColor: colors.primary.withValues(alpha: 0.09),
        selectedColor: colors.primary,
        leading: Icon(icon, size: 19),
        title: Text(
          label,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        onTap: onTap,
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox(
        width: 28,
        height: 28,
        child: Material(
          color: Theme.of(context).colorScheme.primary,
          shape: ContinuousRectangleBorder(
            borderRadius: BorderRadius.circular(9),
          ),
          child: const Center(
            child: Icon(Icons.check_rounded, size: 19, color: Colors.white),
          ),
        ),
      ),
      const SizedBox(width: 9),
      Text('TasKo', style: Theme.of(context).textTheme.titleMedium),
    ],
  );
}

class _Destination {
  const _Destination(this.label, this.path, this.icon);

  final String label;
  final String path;
  final IconData icon;
}
