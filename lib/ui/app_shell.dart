import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'settings_panel.dart';

class AppShell extends StatefulWidget {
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
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  Widget build(BuildContext context) {
    final location = GoRouterState.of(context).uri.path;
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
              destinations: AppShell._destinations.take(4).map((destination) {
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
    final index = AppShell._destinations
        .take(4)
        .toList()
        .indexWhere((item) => item.path == location);
    return index < 0 ? 0 : index;
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.location, required this.onSettingsPressed});

  final String location;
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
                onTap: null,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 14,
                        child: Icon(Icons.workspaces_outline, size: 16),
                      ),
                      SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          'Personal Workspace',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Icon(Icons.unfold_more, size: 18),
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
                selected: location == item.path,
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
              'LOCAL WORKSPACE',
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
