import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/local_database.dart';
import '../data/supabase_config.dart';
import 'flat_components.dart';
import 'settings_panel.dart';
import 'theme.dart';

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
          final p = context.palette;
          return Scaffold(
            key: _scaffoldKey,
            endDrawer: _settingsDrawer(constraints.maxWidth),
            appBar: AppBar(
              centerTitle: false,
              titleSpacing: 8,
              title: Material(
                color: p.subtleSurface,
                borderRadius: BorderRadius.circular(
                  TaskspaceTheme.controlRadius,
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  borderRadius: BorderRadius.circular(
                    TaskspaceTheme.controlRadius,
                  ),
                  onTap: () => _openWorkspacePicker(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.workspaces_outline,
                          size: 17,
                          color: p.accent,
                        ),
                        const SizedBox(width: 8),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 180),
                          child: Text(
                            currentWorkspace?.name ?? 'Workspace',
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.unfold_more_rounded,
                          size: 17,
                          color: p.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                IconButton(
                  tooltip: 'Settings',
                  onPressed: _openSettings,
                  icon: const Icon(Icons.settings_outlined),
                ),
              ],
            ),
            body: widget.child,
            bottomNavigationBar: Container(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: context.palette.border, width: 1),
                ),
              ),
              child: NavigationBar(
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
                        ws.isOnline ? 'Online workspace' : 'Local',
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
    final supabaseConfig = await ref.read(supabaseConfigProvider.future);
    final supabaseConfigured = supabaseConfig.isConfigured;
    if (!mounted) return;
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();
    var workspaceKind = 'local';
    var openSettingsAfter = false;
    final created = await showDialog<WorkspaceRecord?>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('New workspace'),
          content: SizedBox(
            width: 380,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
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
                  const SizedBox(height: 12),
                  SegmentedButton<String>(
                    showSelectedIcon: false,
                    selected: {workspaceKind},
                    onSelectionChanged: (selection) {
                      final next = selection.first;
                      if (next == 'shared' && !supabaseConfigured) return;
                      setState(() => workspaceKind = next);
                    },
                    segments: [
                      const ButtonSegment(
                        value: 'local',
                        icon: Icon(Icons.laptop_outlined, size: 17),
                        label: Text('Local'),
                      ),
                      ButtonSegment(
                        value: 'shared',
                        enabled: supabaseConfigured,
                        icon: const Icon(Icons.cloud_outlined, size: 17),
                        label: const Text('Online'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (!supabaseConfigured)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            'Set up your Supabase URL and key in Settings to create online workspaces.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            openSettingsAfter = true;
                            Navigator.of(context).pop();
                          },
                          child: const Text('Settings'),
                        ),
                      ],
                    )
                  else
                    Text(
                      workspaceKind == 'shared'
                          ? 'Online workspaces let you add members by UUID.'
                          : 'Local workspaces stay private to this device.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                ],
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
                final kind = supabaseConfigured ? workspaceKind : 'local';
                final ws = await ref
                    .read(localDatabaseProvider)
                    .createWorkspace(
                      controller.text,
                      kind: kind,
                      ownerUserId: kind == 'shared'
                          ? supabaseConfig.userUuid
                          : null,
                    );
                if (context.mounted) Navigator.of(context).pop(ws);
              },
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (openSettingsAfter && mounted) {
      _openSettings();
      return;
    }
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
    final p = context.palette;
    return SafeArea(
      child: Container(
        decoration: BoxDecoration(
          color: p.surface,
          border: Border(right: BorderSide(color: p.border, width: 1)),
        ),
        padding: const EdgeInsets.fromLTRB(10, 14, 14, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Material(
              color: p.subtleSurface,
              borderRadius: BorderRadius.circular(TaskspaceTheme.controlRadius),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                borderRadius: BorderRadius.circular(
                  TaskspaceTheme.controlRadius,
                ),
                onTap: onWorkspacePressed,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 9,
                  ),
                  child: Row(
                    children: [
                      FlatIconBadge(
                        icon: Icons.workspaces_outline,
                        compact: true,
                        color: p.accent,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              workspaceName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                            Text(
                              workspaceKind == 'shared' ? 'Online' : 'Local',
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.unfold_more_rounded,
                        size: 18,
                        color: p.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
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
            Divider(color: p.border),
            const SizedBox(height: 8),
            _NavItem(
              label: 'Settings',
              icon: Icons.settings_outlined,
              selected: false,
              onTap: onSettingsPressed,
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
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: selected ? p.tint(p.accent) : Colors.transparent,
        borderRadius: BorderRadius.circular(TaskspaceTheme.controlRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          borderRadius: BorderRadius.circular(TaskspaceTheme.controlRadius),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 19,
                  color: selected ? p.accent : p.textSecondary,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected ? p.accent : p.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Destination {
  const _Destination(this.label, this.path, this.icon);

  final String label;
  final String path;
  final IconData icon;
}
