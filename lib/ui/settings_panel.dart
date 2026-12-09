import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/local_database.dart';
import '../data/supabase_config.dart';
import 'flat_components.dart';
import 'theme.dart';

/// Opens settings in a left-sided sheet occupying at least 2/3 of the screen.
Future<void> showSettingsSheet(BuildContext context) {
  return showLeftSideSheet<void>(
    context: context,
    barrierLabel: 'Close settings',
    builder: (_) => const SettingsPanel(),
  );
}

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
        appearance.customAccent ?? TaskspaceTheme.accentOptions.first.lightColor;

    return LeftSheetScaffold(
      eyebrow: 'PREFERENCES',
      title: 'Settings',
      subtitle: 'Configure appearance, workspace sync account, and local data.',
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FlatCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const EyebrowText('APPEARANCE'),
                      const SizedBox(height: 6),
                      Text(
                        'Theme & Accent',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 14),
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
                      const SizedBox(height: 20),
                      Text(
                        'Brand accent',
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (final option in TaskspaceTheme.accentOptions)
                            Builder(
                              builder: (context) {
                                final isSelected =
                                    selectedAccent.toARGB32() ==
                                    option.lightColor.toARGB32();
                                final previewColor = p.isDark
                                    ? option.darkColor
                                    : option.lightColor;
                                return InkWell(
                                  borderRadius: BorderRadius.circular(
                                    TaskspaceTheme.controlRadius,
                                  ),
                                  onTap: () => ref
                                      .read(appearanceProvider.notifier)
                                      .setAccent(
                                        option.isDefault
                                            ? null
                                            : option.lightColor,
                                      ),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 9,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? p.subtleSurface
                                          : p.surface,
                                      borderRadius: BorderRadius.circular(
                                        TaskspaceTheme.controlRadius,
                                      ),
                                      border: Border.all(
                                        color: isSelected
                                            ? p.textPrimary
                                            : p.border,
                                        width: isSelected ? 1.5 : 1,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 14,
                                          height: 14,
                                          decoration: BoxDecoration(
                                            color: previewColor,
                                            borderRadius: BorderRadius.circular(
                                              3,
                                            ),
                                            border: Border.all(color: p.border),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          option.name,
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelLarge
                                              ?.copyWith(
                                                color: isSelected
                                                    ? p.textPrimary
                                                    : p.textSecondary,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _buildAccountCard(context, p, config),
                if (!kIsWeb) ...[
                  const SizedBox(height: 16),
                  FlatCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const EyebrowText('STORAGE'),
                        const SizedBox(height: 6),
                        Text(
                          'Local data',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Remove local workspaces, projects, tasks, and cached data from this device.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 14),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: OutlinedButton.icon(
                            onPressed: _busy ? null : _confirmDeleteData,
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 17,
                            ),
                            label: const Text('Delete data'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: p.errorTone.foreground,
                              backgroundColor: p.errorTone.background,
                              side: BorderSide(color: p.errorTone.border),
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
    final isAnonymousDebug = config?.isAnonymousDebug ?? false;

    return FlatCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const EyebrowText('ACCOUNT'),
          const SizedBox(height: 6),
          Text('Workspace sync', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          if (isAnonymousDebug) ...[
            Text(
              'Running anonymously in debug mode. Sign-in is disabled for local development.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ] else if (session != null) ...[
            Text(
              'Signed in as ${session.displayName}${session.email.isNotEmpty ? ' (${session.email})' : ''}.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            const EyebrowText('MEMBER UUID'),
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
                      style: TaskspaceTheme.monoStyle(
                        context,
                        fontSize: 12.5,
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
                      size: 16,
                      color: p.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _busy ? null : () => _signOut(session),
                icon: const Icon(Icons.logout_rounded, size: 16),
                label: Text(_busy ? 'Signing out…' : 'Sign out'),
              ),
            ),
          ] else if (isOffline) ...[
            Text(
              'Using Offline mode. Sign in to sync your workspaces across devices.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _busy ? null : _exitOfflineMode,
                icon: const Icon(Icons.login_rounded, size: 16),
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
      Navigator.of(context).maybePop();
    }
  }

  Future<void> _exitOfflineMode() async {
    setState(() => _busy = true);
    await ref.read(supabaseAuthServiceProvider).exitOfflineMode();
    ref.invalidate(supabaseConfigProvider);
    if (mounted) {
      setState(() => _busy = false);
      Navigator.of(context).maybePop();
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
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: context.palette.negative,
              side: BorderSide(color: context.palette.negative),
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
      Navigator.of(context).maybePop();
    }
  }
}
