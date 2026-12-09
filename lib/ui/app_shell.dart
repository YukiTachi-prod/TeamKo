import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/local_database.dart';
import '../data/supabase_config.dart';
import '../data/supabase_remote_service.dart';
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
  Timer? _syncTimer;
  Timer? _pushDebounce;
  bool _syncing = false;
  bool _syncQueued = false;
  LocalDatabase? _attachedDb;

  @override
  void initState() {
    super.initState();
    _attachedDb = ref.read(localDatabaseProvider);
    _attachedDb!.onLocalDataChanged = _schedulePushSync;
    Future.microtask(_syncRemoteIfAuthenticated);
    _syncTimer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => _syncRemoteIfAuthenticated(),
    );
  }

  @override
  void dispose() {
    if (_attachedDb?.onLocalDataChanged == _schedulePushSync) {
      _attachedDb?.onLocalDataChanged = null;
    }
    _pushDebounce?.cancel();
    _syncTimer?.cancel();
    super.dispose();
  }

  void _schedulePushSync() {
    _pushDebounce?.cancel();
    _pushDebounce = Timer(
      const Duration(milliseconds: 400),
      _syncRemoteIfAuthenticated,
    );
  }

  Future<void> _syncRemoteIfAuthenticated() async {
    if (!mounted) return;
    if (_syncing) {
      _syncQueued = true;
      return;
    }
    _syncing = true;
    try {
      final config = await ref.read(supabaseConfigProvider.future);
      if (!config.isAuthenticated || !mounted) return;
      final summary = await ref
          .read(supabaseRemoteServiceProvider)
          .syncOnlineWorkspacesAndNotifications(
            config: config,
            db: ref.read(localDatabaseProvider),
          );
      if (summary != null && mounted) {
        invalidateWorkspaceData(ref);
      }
    } catch (_) {
      // Offline or transient failure; local SQLite remains available.
    } finally {
      _syncing = false;
      if (_syncQueued && mounted) {
        _syncQueued = false;
        Future.microtask(_syncRemoteIfAuthenticated);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final location = GoRouterState.of(context).uri.path;
    final currentWorkspace = ref.watch(currentWorkspaceProvider).asData?.value;
    final supabaseConfig = ref.watch(supabaseConfigProvider).asData?.value;
    final notifications =
        ref.watch(notificationsProvider).asData?.value ?? const [];
    final currentUserId = supabaseConfig?.userUuid;
    ref.read(localDatabaseProvider).activeUserId = currentUserId;
    final unreadCount = notifications
        .where(
          (n) =>
              !n.isRead && (currentUserId == null || n.userId == currentUserId),
        )
        .length;

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 760;
        if (compact) {
          final p = context.palette;
          return Scaffold(
            appBar: PreferredSize(
              preferredSize: const Size.fromHeight(64),
              child: ClipRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                  child: Container(
                    decoration: BoxDecoration(
                      color: p.background.withValues(alpha: 0.85),
                      border: Border(
                        bottom: BorderSide(color: p.border, width: 1),
                      ),
                    ),
                    child: AppBar(
                      backgroundColor: Colors.transparent,
                      centerTitle: false,
                      titleSpacing: 16,
                      title: Material(
                        color: p.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            TaskspaceTheme.controlRadius,
                          ),
                          side: BorderSide(color: p.border, width: 1),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => _openWorkspacesSheet(context),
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
                                  size: 16,
                                  color: p.textPrimary,
                                ),
                                const SizedBox(width: 8),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 170,
                                  ),
                                  child: Text(
                                    currentWorkspace?.name ?? 'Workspace',
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.labelLarge,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.unfold_more_rounded,
                                  size: 16,
                                  color: p.textMuted,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      actions: [
                        IconButton(
                          tooltip: 'Notifications',
                          onPressed: () => _openNotificationsSheet(context),
                          icon: Badge(
                            isLabelVisible: unreadCount > 0,
                            backgroundColor: p.accent,
                            textColor: p.accentForeground,
                            label: Text('$unreadCount'),
                            child: const Icon(
                              Icons.notifications_outlined,
                              size: 20,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Settings',
                          onPressed: _openSettings,
                          icon: const Icon(Icons.settings_outlined, size: 20),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            body: widget.child,
            bottomNavigationBar: Container(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: p.border, width: 1),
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
          body: Row(
            children: [
              SizedBox(
                width: 248,
                child: _Sidebar(
                  location: location,
                  workspaceName:
                      currentWorkspace?.name ?? 'Personal Workspace',
                  workspaceKind: currentWorkspace?.kind ?? 'local',
                  unreadNotifications: unreadCount,
                  onWorkspacePressed: () => _openWorkspacesSheet(context),
                  onNotificationsPressed: () =>
                      _openNotificationsSheet(context),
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

  void _openSettings() {
    showSettingsSheet(context);
  }

  int _selectedIndex(String location) {
    final index = AppShell._destinations.indexWhere(
      (item) =>
          location == item.path ||
          (item.path != '/' && location.startsWith('${item.path}/')),
    );
    return index < 0 ? 0 : index;
  }

  Future<void> _openWorkspacesSheet(BuildContext context) async {
    unawaited(_syncRemoteIfAuthenticated());
    await showLeftSideSheet<void>(
      context: context,
      barrierLabel: 'Close workspaces',
      builder: (_) => _WorkspacesSheet(
        onSelectWorkspace: (workspaceId) {
          ref.read(activeWorkspaceIdProvider.notifier).select(workspaceId);
          if (mounted &&
              GoRouterState.of(this.context).uri.path.startsWith('/projects/')) {
            this.context.go('/projects');
          }
        },
        onOpenSettings: () {
          if (mounted) _openSettings();
        },
        onDeleteWorkspace: _deleteWorkspace,
      ),
    );
  }

  Future<void> _openNotificationsSheet(BuildContext context) async {
    unawaited(_syncRemoteIfAuthenticated());
    await showLeftSideSheet<void>(
      context: context,
      barrierLabel: 'Close notifications',
      builder: (sheetContext) => Consumer(
        builder: (context, ref, _) {
          final p = context.palette;
          final supabaseConfig = ref.watch(supabaseConfigProvider).asData?.value;
          final currentUserId = supabaseConfig?.userUuid;
          final notificationsAsync = ref.watch(notificationsProvider);
          final allItems = notificationsAsync.asData?.value ?? const [];
          final items = currentUserId == null
              ? allItems
              : allItems.where((n) => n.userId == currentUserId).toList();
          final hasUnread = items.any((n) => !n.isRead);

          return LeftSheetScaffold(
            eyebrow: 'INBOX',
            title: 'Notifications',
            subtitle: hasUnread
                ? '${items.where((n) => !n.isRead).length} unread workspace updates'
                : 'Workspace invites and activity updates.',
            headerActions: [
              if (hasUnread)
                TextButton(
                  onPressed: () async {
                    await ref
                        .read(localDatabaseProvider)
                        .markAllNotificationsRead(userId: currentUserId);
                    if (supabaseConfig != null &&
                        supabaseConfig.isAuthenticated) {
                      unawaited(
                        ref
                            .read(supabaseRemoteServiceProvider)
                            .markAllNotificationsRead(config: supabaseConfig),
                      );
                    }
                    ref.invalidate(notificationsProvider);
                  },
                  child: const Text('Mark all read'),
                ),
              IconButton(
                tooltip: 'Refresh',
                onPressed: _syncRemoteIfAuthenticated,
                icon: const Icon(Icons.refresh_rounded, size: 19),
              ),
            ],
            body: notificationsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => Center(
                child: Text(
                  'Could not load notifications.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              data: (_) {
                if (items.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: FlatCard(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const FlatIconBadge(
                                icon: Icons.notifications_none_rounded,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'All caught up',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                supabaseConfig?.isAuthenticated == true
                                    ? 'No notifications yet. Workspace invites will appear here.'
                                    : 'Sign in to your account in Settings to receive workspace invite notifications.',
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }
                return ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 760),
                      child: Container(
                        decoration: BoxDecoration(
                          color: p.surface,
                          borderRadius: BorderRadius.circular(
                            TaskspaceTheme.cardRadius,
                          ),
                          border: Border.all(color: p.border),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: [
                            for (var i = 0; i < items.length; i++) ...[
                              if (i > 0) Divider(height: 1, color: p.border),
                              _NotificationRow(
                                item: items[i],
                                onTap: () async {
                                  final item = items[i];
                                  if (!item.isRead) {
                                    await ref
                                        .read(localDatabaseProvider)
                                        .markNotificationRead(item.id);
                                    if (supabaseConfig != null &&
                                        supabaseConfig.isAuthenticated) {
                                      unawaited(
                                        ref
                                            .read(supabaseRemoteServiceProvider)
                                            .markNotificationRead(
                                              config: supabaseConfig,
                                              notificationId: item.id,
                                            ),
                                      );
                                    }
                                    ref.invalidate(notificationsProvider);
                                  }
                                  ref
                                      .read(activeWorkspaceIdProvider.notifier)
                                      .select(item.workspaceId);
                                  if (sheetContext.mounted) {
                                    Navigator.of(sheetContext).pop();
                                  }
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }

  Future<bool> _deleteWorkspace(WorkspaceRecord workspace) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete workspace?'),
        content: Text(
          '“${workspace.name}” will be removed from your workspace list.',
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
    if (confirmed != true) return false;
    await ref.read(localDatabaseProvider).deleteWorkspace(workspace.id);
    if (ref.read(activeWorkspaceIdProvider) == workspace.id) {
      ref.read(activeWorkspaceIdProvider.notifier).select(null);
    }
    invalidateWorkspaceData(ref);
    return true;
  }
}

class _NotificationRow extends StatelessWidget {
  const _NotificationRow({required this.item, required this.onTap});

  final NotificationRecord item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: item.isRead ? p.surface : p.subtleSurface.withValues(alpha: 0.65),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FlatIconBadge(
                icon: item.kind == 'workspace_invite'
                    ? Icons.group_add_outlined
                    : Icons.notifications_outlined,
                compact: true,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                        ),
                        if (!item.isRead)
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: p.accent,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.message,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Open workspace · ${MaterialLocalizations.of(context).formatMediumDate(item.createdAt)}',
                      style: TaskspaceTheme.monoStyle(
                        context,
                        fontSize: 11,
                        color: p.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WorkspacesSheet extends ConsumerStatefulWidget {
  const _WorkspacesSheet({
    required this.onSelectWorkspace,
    required this.onOpenSettings,
    required this.onDeleteWorkspace,
  });

  final ValueChanged<String> onSelectWorkspace;
  final VoidCallback onOpenSettings;
  final Future<bool> Function(WorkspaceRecord workspace) onDeleteWorkspace;

  @override
  ConsumerState<_WorkspacesSheet> createState() => _WorkspacesSheetState();
}

class _WorkspacesSheetState extends ConsumerState<_WorkspacesSheet> {
  final _createFormKey = GlobalKey<FormState>();
  final _newNameController = TextEditingController();
  final _renameController = TextEditingController();
  String _newKind = 'local';
  bool _creating = false;
  String? _renamingWorkspaceId;
  bool _savingRename = false;

  @override
  void dispose() {
    _newNameController.dispose();
    _renameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final workspacesAsync = ref.watch(workspacesProvider);
    final activeAsync = ref.watch(currentWorkspaceProvider);
    final supabaseConfig = ref.watch(supabaseConfigProvider).asData?.value;
    final supabaseConfigured = supabaseConfig?.isConfigured ?? false;
    final supabaseAuthenticated = supabaseConfig?.isAuthenticated ?? false;

    final workspaces =
        workspacesAsync.asData?.value ?? const <WorkspaceRecord>[];
    final activeId = activeAsync.asData?.value.id;

    return LeftSheetScaffold(
      eyebrow: 'DIRECTORY',
      title: 'Workspaces',
      subtitle: 'Switch active workspace, rename existing ones, or create new ones.',
      body: LayoutBuilder(
        builder: (context, constraints) {
          final twoColumn = constraints.maxWidth >= 680;

          final workspaceList = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              EyebrowText('YOUR WORKSPACES (${workspaces.length})'),
              const SizedBox(height: 12),
              if (workspacesAsync.isLoading && workspaces.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else
                Container(
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(
                      TaskspaceTheme.cardRadius,
                    ),
                    border: Border.all(color: p.border),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      for (var i = 0; i < workspaces.length; i++) ...[
                        if (i > 0) Divider(height: 1, color: p.border),
                        _buildWorkspaceItem(
                          context,
                          workspaces[i],
                          isCurrent: workspaces[i].id == activeId,
                          canDelete: workspaces.length > 1,
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          );

          final createForm = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const EyebrowText('CREATE WORKSPACE'),
              const SizedBox(height: 12),
              FlatCard(
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: _createFormKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        controller: _newNameController,
                        maxLength: 100,
                        decoration: const InputDecoration(
                          labelText: 'Workspace name',
                          hintText: 'e.g. Thesis Group A',
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Enter a workspace name.';
                          }
                          return null;
                        },
                        onFieldSubmitted: (_) => _createWorkspace(
                          supabaseConfig,
                          supabaseAuthenticated,
                        ),
                      ),
                      const SizedBox(height: 12),
                      SegmentedButton<String>(
                        showSelectedIcon: false,
                        selected: {_newKind},
                        onSelectionChanged: (selection) {
                          final next = selection.first;
                          if (next == 'shared' && !supabaseAuthenticated) {
                            return;
                          }
                          setState(() => _newKind = next);
                        },
                        segments: [
                          const ButtonSegment(
                            value: 'local',
                            icon: Icon(Icons.laptop_outlined, size: 16),
                            label: Text('Local'),
                          ),
                          ButtonSegment(
                            value: 'shared',
                            enabled: supabaseAuthenticated,
                            icon: const Icon(Icons.cloud_outlined, size: 16),
                            label: const Text('Online'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (!supabaseAuthenticated)
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                !supabaseConfigured
                                    ? 'Configure Supabase in Settings to create online workspaces.'
                                    : 'Sign in via Settings to create online workspaces.',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                            TextButton(
                              onPressed: () {
                                Navigator.of(context).pop();
                                widget.onOpenSettings();
                              },
                              child: const Text('Settings'),
                            ),
                          ],
                        )
                      else
                        Text(
                          _newKind == 'shared'
                              ? 'Online workspaces let you invite teammates by Supabase UUID.'
                              : 'Local workspaces stay private to this device.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: _creating
                            ? null
                            : () => _createWorkspace(
                                supabaseConfig,
                                supabaseAuthenticated,
                              ),
                        icon: const Icon(Icons.add_rounded, size: 17),
                        label: Text(
                          _creating ? 'Creating…' : 'Create workspace',
                        ),
                      ),
                    ],
                  ),
                ),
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
                    child: workspaceList,
                  ),
                ),
                VerticalDivider(width: 1, color: p.border),
                Expanded(
                  flex: 4,
                  child: Container(
                    color: p.background,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: createForm,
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
                workspaceList,
                const SizedBox(height: 24),
                Divider(height: 1, color: p.border),
                const SizedBox(height: 24),
                createForm,
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildWorkspaceItem(
    BuildContext context,
    WorkspaceRecord ws, {
    required bool isCurrent,
    required bool canDelete,
  }) {
    final p = context.palette;
    final isRenaming = _renamingWorkspaceId == ws.id;

    if (isRenaming) {
      return Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _renameController,
                autofocus: true,
                maxLength: 100,
                decoration: const InputDecoration(
                  labelText: 'Rename workspace',
                  counterText: '',
                ),
                onSubmitted: (_) => _saveRename(ws),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              onPressed: _savingRename
                  ? null
                  : () => setState(() => _renamingWorkspaceId = null),
              child: const Text('Cancel'),
            ),
            const SizedBox(width: 6),
            FilledButton(
              onPressed: _savingRename ? null : () => _saveRename(ws),
              child: Text(_savingRename ? 'Saving…' : 'Save'),
            ),
          ],
        ),
      );
    }

    return Material(
      color: isCurrent ? p.subtleSurface.withValues(alpha: 0.7) : p.surface,
      child: InkWell(
        onTap: () {
          widget.onSelectWorkspace(ws.id);
          Navigator.of(context).pop();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              FlatIconBadge(
                icon: ws.isOnline
                    ? Icons.cloud_outlined
                    : Icons.workspaces_outline,
                compact: true,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            ws.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                        ),
                        if (isCurrent) ...[
                          const SizedBox(width: 8),
                          FlatPill(label: 'Active', tone: p.successTone),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      ws.isOnline ? 'Online workspace' : 'Local device',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Workspace actions',
                onSelected: (action) async {
                  if (action == 'rename') {
                    setState(() {
                      _renamingWorkspaceId = ws.id;
                      _renameController.text = ws.name;
                    });
                  } else if (action == 'delete') {
                    await widget.onDeleteWorkspace(ws);
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'rename', child: Text('Rename')),
                  if (canDelete)
                    const PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _saveRename(WorkspaceRecord ws) async {
    final trimmed = _renameController.text.trim();
    if (trimmed.isEmpty) return;
    setState(() => _savingRename = true);
    try {
      await ref.read(localDatabaseProvider).renameWorkspace(ws.id, trimmed);
      if (ws.isOnline) {
        final config = await ref.read(supabaseConfigProvider.future);
        if (config.isAuthenticated) {
          unawaited(
            ref
                .read(supabaseRemoteServiceProvider)
                .renameRemoteWorkspace(
                  config: config,
                  workspaceId: ws.id,
                  name: trimmed,
                ),
          );
        }
      }
      invalidateWorkspaceData(ref);
      if (mounted) setState(() => _renamingWorkspaceId = null);
    } finally {
      if (mounted) setState(() => _savingRename = false);
    }
  }

  Future<void> _createWorkspace(
    SupabaseConfig? supabaseConfig,
    bool supabaseAuthenticated,
  ) async {
    if (!_createFormKey.currentState!.validate()) return;
    setState(() => _creating = true);
    try {
      final kind = supabaseAuthenticated ? _newKind : 'local';
      final ws = await ref
          .read(localDatabaseProvider)
          .createWorkspace(
            _newNameController.text,
            kind: kind,
            ownerUserId: kind == 'shared' ? supabaseConfig?.userUuid : null,
            ownerDisplayName: kind == 'shared'
                ? supabaseConfig?.session?.displayName
                : null,
          );
      if (kind == 'shared' &&
          supabaseAuthenticated &&
          supabaseConfig != null) {
        try {
          await ref
              .read(supabaseRemoteServiceProvider)
              .ensureWorkspaceOnRemote(supabaseConfig, ws);
        } catch (error) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Created locally, but Supabase sync failed: $error',
                ),
              ),
            );
          }
        }
      }
      ref.invalidate(workspacesProvider);
      widget.onSelectWorkspace(ws.id);
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.location,
    required this.workspaceName,
    required this.workspaceKind,
    required this.unreadNotifications,
    required this.onWorkspacePressed,
    required this.onNotificationsPressed,
    required this.onSettingsPressed,
  });

  final String location;
  final String workspaceName;
  final String workspaceKind;
  final int unreadNotifications;
  final VoidCallback onWorkspacePressed;
  final VoidCallback onNotificationsPressed;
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
        padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Material(
              color: p.background,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(
                  TaskspaceTheme.controlRadius,
                ),
                side: BorderSide(color: p.border, width: 1),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onWorkspacePressed,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 9,
                  ),
                  child: Row(
                    children: [
                      FlatIconBadge(
                        icon: workspaceKind == 'shared'
                            ? Icons.cloud_outlined
                            : Icons.workspaces_outline,
                        compact: true,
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
                        size: 16,
                        color: p.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 10),
              child: EyebrowText('WORKSPACE'),
            ),
            const SizedBox(height: 8),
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
            const SizedBox(height: 12),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 10),
              child: EyebrowText('SYSTEM'),
            ),
            const SizedBox(height: 6),
            _NavItem(
              label: 'Notifications',
              icon: Icons.notifications_outlined,
              selected: false,
              badgeCount: unreadNotifications,
              onTap: onNotificationsPressed,
            ),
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
    this.badgeCount = 0,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Material(
        color: selected ? p.subtleSurface : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(TaskspaceTheme.controlRadius),
          side: selected
              ? BorderSide(color: p.border, width: 1)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: selected ? p.textPrimary : p.textSecondary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected ? p.textPrimary : p.textSecondary,
                    ),
                  ),
                ),
                if (badgeCount > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: p.accent,
                      borderRadius: BorderRadius.circular(
                        TaskspaceTheme.badgeRadius,
                      ),
                    ),
                    child: Text(
                      '$badgeCount',
                      style: TaskspaceTheme.monoStyle(
                        context,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: p.accentForeground,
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
