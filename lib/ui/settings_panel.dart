import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/local_database.dart';
import '../data/supabase_config.dart';
import 'flat_components.dart';
import 'theme.dart';

class SettingsPanel extends ConsumerStatefulWidget {
  const SettingsPanel({super.key});

  @override
  ConsumerState<SettingsPanel> createState() => _SettingsPanelState();
}

class _SettingsPanelState extends ConsumerState<SettingsPanel> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final appearance = ref.watch(appearanceProvider);
    final configAsync = ref.watch(supabaseConfigProvider);
    final config = configAsync.asData?.value;
    final selectedAccent =
        appearance.customAccent ?? TaskspaceTheme.accentPresets.first;

    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Settings',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: 'Close settings',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: p.border),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                FlatCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Appearance',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      SegmentedButton<ThemeMode>(
                        showSelectedIcon: false,
                        selected: {appearance.themeMode},
                        onSelectionChanged: (set) => ref
                            .read(appearanceProvider.notifier)
                            .setThemeMode(set.first),
                        segments: const [
                          ButtonSegment(
                            value: ThemeMode.system,
                            label: Text('System'),
                          ),
                          ButtonSegment(
                            value: ThemeMode.light,
                            label: Text('Light'),
                          ),
                          ButtonSegment(
                            value: ThemeMode.dark,
                            label: Text('Dark'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Accent color',
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (
                            var i = 0;
                            i < TaskspaceTheme.accentPresets.length;
                            i++
                          )
                            Builder(
                              builder: (context) {
                                final swatch = TaskspaceTheme.accentPresets[i];
                                final isSelected =
                                    selectedAccent.toARGB32() ==
                                    swatch.toARGB32();
                                return GestureDetector(
                                  onTap: () => ref
                                      .read(appearanceProvider.notifier)
                                      .setAccent(i == 0 ? null : swatch),
                                  child: Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: swatch,
                                      borderRadius: BorderRadius.circular(10),
                                      border: isSelected
                                          ? Border.all(
                                              color: p.textPrimary,
                                              width: 2,
                                            )
                                          : null,
                                    ),
                                    alignment: Alignment.center,
                                    child: isSelected
                                        ? Icon(
                                            Icons.check_rounded,
                                            size: 16,
                                            color:
                                                TaskspaceTheme.contrastForeground(
                                                  swatch,
                                                ),
                                          )
                                        : null,
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _buildAccountCard(context, p, config),
                if (!kIsWeb) ...[
                  const SizedBox(height: 12),
                  FlatCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Local data',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Remove local workspaces, projects, tasks, and cached data from this device.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: OutlinedButton.icon(
                            onPressed: _busy ? null : _confirmDeleteData,
                            icon: const Icon(Icons.delete_outline_rounded),
                            label: const Text('Delete data'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: p.negative,
                              side: BorderSide(color: p.tint(p.negative)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAccountCard(
    BuildContext context,
    TaskspacePalette p,
    SupabaseConfig? config,
  ) {
    final session = config?.session;
    final isOffline = config?.isOfflineMode ?? false;

    return FlatCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Account', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          if (session != null) ...[
            Text(
              'Signed in as ${session.displayName}${session.email.isNotEmpty ? ' (${session.email})' : ''}.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            Text(
              'Your Member UUID',
              style: Theme.of(context).textTheme.labelMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Share this UUID so teammates can add you to an online workspace.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
              decoration: BoxDecoration(
                color: p.subtleSurface,
                borderRadius: BorderRadius.circular(
                  TaskspaceTheme.controlRadius,
                ),
                border: Border.all(color: p.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SelectableText(
                      session.userId,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Copy UUID',
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: session.userId));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Copied your UUID'),
                          duration: Duration(seconds: 2),
                        ),
                      );
                    },
                    icon: Icon(
                      Icons.copy_rounded,
                      size: 18,
                      color: p.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _busy ? null : () => _signOut(session),
                icon: const Icon(Icons.logout_rounded, size: 17),
                label: Text(_busy ? 'Signing out…' : 'Sign out'),
              ),
            ),
          ] else if (isOffline) ...[
            Text(
              'Using Offline mode. Sign in to sync your workspaces across devices.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _busy ? null : _exitOfflineMode,
                icon: const Icon(Icons.login_rounded, size: 17),
                label: const Text('Exit offline mode'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _signOut(SupabaseAuthSession session) async {
    setState(() => _busy = true);
    await ref
        .read(supabaseAuthServiceProvider)
        .signOut(accessToken: session.accessToken);
    ref.invalidate(supabaseConfigProvider);
    if (mounted) {
      setState(() => _busy = false);
    }
  }

  Future<void> _exitOfflineMode() async {
    setState(() => _busy = true);
    await ref.read(supabaseAuthServiceProvider).exitOfflineMode();
    ref.invalidate(supabaseConfigProvider);
    if (mounted) {
      setState(() => _busy = false);
    }
  }

  Future<void> _confirmDeleteData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete local data?'),
        content: const Text(
          'This permanently removes your local workspaces, projects, tasks, and comments from this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.onError,
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Delete data'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _busy = true);
    await ref.read(localDatabaseProvider).clearLocalData();
    final preferences = await SharedPreferences.getInstance();
    await SupabaseAuthService.clearSession(preferences);
    await preferences.setBool(kOfflineModeKey, false);
    ref.invalidate(supabaseConfigProvider);
    ref.read(activeWorkspaceIdProvider.notifier).select(null);
    invalidateWorkspaceData(ref);
    if (mounted) {
      setState(() => _busy = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Local data deleted.')));
    }
  }
}
