import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../data/local_database.dart';
import '../data/supabase_config.dart';
import '../data/supabase_remote_service.dart';
import 'flat_components.dart';
import 'theme.dart';

class SettingsPanel extends ConsumerStatefulWidget {
  const SettingsPanel({super.key});

  @override
  ConsumerState<SettingsPanel> createState() => _SettingsPanelState();
}

class _SettingsPanelState extends ConsumerState<SettingsPanel> {
  final _urlController = TextEditingController();
  final _publicKeyController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _displayNameController = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  bool _checkingConnection = false;
  bool _showPublicKey = false;
  bool _showPassword = false;
  bool _isSignUpMode = false;
  bool _authBusy = false;
  String _savedUrl = '';
  String _savedPublicKey = '';
  String? _connectionMessage;
  String? _authMessage;
  bool _authMessageIsError = false;
  SupabaseAuthSession? _session;
  DateTime? _lastSuccessfulCheck;

  bool get _hasSavedSupabaseConfig =>
      _savedUrl.trim().isNotEmpty && _savedPublicKey.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _loadSavedSettings();
  }

  @override
  void dispose() {
    _urlController.dispose();
    _publicKeyController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _displayNameController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedSettings() async {
    final preferences = await SharedPreferences.getInstance();
    final url = preferences.getString(kSupabaseUrlKey) ?? '';
    final key = preferences.getString(kSupabasePublicKey) ?? '';
    final configured = url.trim().isNotEmpty && key.trim().isNotEmpty;
    final session = configured
        ? SupabaseAuthService.loadSession(preferences)
        : null;
    if (!mounted) return;
    setState(() {
      _urlController.text = url;
      _publicKeyController.text = key;
      _savedUrl = url;
      _savedPublicKey = key;
      _session = session;
      final lastCheck = preferences.getString(kSupabaseLastConnectionKey);
      _lastSuccessfulCheck = lastCheck == null
          ? null
          : DateTime.tryParse(lastCheck);
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final appearance = ref.watch(appearanceProvider);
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
          if (_loading)
            const Expanded(child: Center(child: CircularProgressIndicator()))
          else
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
                                  final swatch =
                                      TaskspaceTheme.accentPresets[i];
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
                  FlatCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Cloud & synchronization',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Add your Supabase project details to prepare this workspace for collaboration.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _urlController,
                          keyboardType: TextInputType.url,
                          autocorrect: false,
                          decoration: const InputDecoration(
                            labelText: 'Supabase project URL',
                            hintText: 'https://your-project.supabase.co',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _publicKeyController,
                          obscureText: !_showPublicKey,
                          autocorrect: false,
                          enableSuggestions: false,
                          decoration: InputDecoration(
                            labelText: 'Public client key',
                            helperText:
                                'Use an sb_publishable key or legacy anon key.',
                            suffixIcon: IconButton(
                              tooltip: _showPublicKey ? 'Hide key' : 'Show key',
                              onPressed: () => setState(
                                () => _showPublicKey = !_showPublicKey,
                              ),
                              icon: Icon(
                                _showPublicKey
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          children: [
                            FilledButton(
                              onPressed: _saving ? null : _saveConfiguration,
                              child: Text(
                                _saving ? 'Saving…' : 'Save configuration',
                              ),
                            ),
                            OutlinedButton(
                              onPressed: _checkingConnection
                                  ? null
                                  : _testConnection,
                              child: Text(
                                _checkingConnection
                                    ? 'Checking…'
                                    : 'Test connection',
                              ),
                            ),
                          ],
                        ),
                        if (_connectionMessage != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            _connectionMessage!,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color:
                                      (_connectionMessage!.startsWith(
                                            'Connection check passed',
                                          ) ||
                                          _connectionMessage!.startsWith(
                                            'Configuration saved',
                                          ) ||
                                          _connectionMessage!.startsWith(
                                            'Connection configuration cleared',
                                          ))
                                      ? p.positive
                                      : p.negative,
                                ),
                          ),
                        ],
                        if (_lastSuccessfulCheck != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            'Last successful check: ${MaterialLocalizations.of(context).formatMediumDate(_lastSuccessfulCheck!.toLocal())}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                        const SizedBox(height: 6),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: _saving ? null : _disconnect,
                            child: const Text(
                              'Disconnect and clear configuration',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_hasSavedSupabaseConfig) ...[
                    const SizedBox(height: 12),
                    _buildSupabaseAccountCard(context, p),
                  ],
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
                          'Remove local workspaces, projects, tasks, and saved connection details from this device.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: OutlinedButton.icon(
                            onPressed: _saving ? null : _confirmDeleteData,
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
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _saveConfiguration() async {
    final url = _urlController.text.trim();
    final publicKey = _publicKeyController.text.trim();
    if (url.isEmpty && publicKey.isEmpty) {
      await _disconnect();
      return;
    }
    final error = _configurationError(url, publicKey);
    if (error != null) {
      _showMessage(error);
      return;
    }

    setState(() => _saving = true);
    final preferences = await SharedPreferences.getInstance();
    final urlChanged = _savedUrl.trim() != url;
    await preferences.setString(kSupabaseUrlKey, url);
    await preferences.setString(kSupabasePublicKey, publicKey);
    if (urlChanged) {
      await SupabaseAuthService.clearSession(preferences);
    }
    ref.invalidate(supabaseConfigProvider);
    if (mounted) {
      setState(() {
        _savedUrl = url;
        _savedPublicKey = publicKey;
        if (urlChanged) {
          _session = null;
          _authMessage = null;
        }
        _saving = false;
        _connectionMessage = 'Configuration saved on this device.';
      });
    }
  }

  Future<void> _testConnection() async {
    final url = _urlController.text.trim();
    final publicKey = _publicKeyController.text.trim();
    final error = _configurationError(url, publicKey);
    if (error != null) {
      _showMessage(error);
      return;
    }

    setState(() {
      _checkingConnection = true;
      _connectionMessage = null;
    });
    final client = http.Client();
    try {
      final projectUri = Uri.parse(url);
      final headers = <String, String>{
        'apikey': publicKey,
        'Accept': 'application/json',
      };
      var response = await client
          .get(projectUri.resolve('/auth/v1/settings'), headers: headers)
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 404) {
        response = await client
            .get(projectUri.resolve('/auth/v1/health'), headers: headers)
            .timeout(const Duration(seconds: 10));
      }

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final now = DateTime.now();
        final preferences = await SharedPreferences.getInstance();
        final urlChanged = _savedUrl.trim() != url;
        await preferences.setString(kSupabaseUrlKey, url);
        await preferences.setString(kSupabasePublicKey, publicKey);
        if (urlChanged) {
          await SupabaseAuthService.clearSession(preferences);
        }
        await preferences.setString(
          kSupabaseLastConnectionKey,
          now.toUtc().toIso8601String(),
        );
        ref.invalidate(supabaseConfigProvider);
        if (mounted) {
          setState(() {
            _savedUrl = url;
            _savedPublicKey = publicKey;
            if (urlChanged) {
              _session = null;
              _authMessage = null;
            }
            _lastSuccessfulCheck = now;
            _connectionMessage =
                'Connection check passed and configuration saved.';
          });
        }
      } else if (mounted) {
        final detail = _extractErrorDetail(response.body);
        final hint = (response.statusCode == 401 || response.statusCode == 403)
            ? 'Check that your public/anon key matches this project.'
            : null;
        final suffix = detail ?? hint;
        setState(
          () => _connectionMessage = suffix == null
              ? 'Connection check returned HTTP ${response.statusCode}.'
              : 'HTTP ${response.statusCode}: $suffix',
        );
      }
    } on TimeoutException {
      if (mounted) {
        setState(
          () => _connectionMessage =
              'Connection timed out. Check your internet connection and project URL.',
        );
      }
    } on http.ClientException catch (error) {
      if (mounted) {
        final detail = error.message.trim();
        setState(
          () => _connectionMessage = detail.isEmpty
              ? 'Could not reach this Supabase project.'
              : 'Could not reach this Supabase project ($detail).',
        );
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _connectionMessage =
              'Connection check failed: $error',
        );
      }
    } finally {
      client.close();
      if (mounted) setState(() => _checkingConnection = false);
    }
  }

  String? _extractErrorDetail(String body) {
    final trimmed = body.trim();
    if (trimmed.isEmpty) return null;
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is Map) {
        for (final key in ['msg', 'message', 'error_description', 'error']) {
          final value = decoded[key];
          if (value is String && value.trim().isNotEmpty) {
            return value.trim();
          }
        }
      }
    } catch (_) {}
    return null;
  }

  String? _configurationError(String url, String publicKey) {
    final uri = Uri.tryParse(url);
    final localHost = uri?.host == 'localhost' || uri?.host == '127.0.0.1';
    if (uri == null ||
        uri.host.isEmpty ||
        (uri.scheme != 'https' && !(uri.scheme == 'http' && localHost))) {
      return 'Enter a valid HTTPS project URL. HTTP is allowed only for localhost.';
    }
    if (publicKey.isEmpty) return 'Enter a public client key.';
    if (publicKey.startsWith('sb_secret_')) {
      return 'Secret keys cannot be used in the app. Enter a publishable key.';
    }
    final segments = publicKey.split('.');
    if (segments.length > 1) {
      try {
        final payload = jsonDecode(
          utf8.decode(base64Url.decode(base64Url.normalize(segments[1]))),
        );
        if (payload is Map && payload['role'] == 'service_role') {
          return 'Service-role keys cannot be used in the app. Enter a public anon key.';
        }
      } on FormatException {
        // New publishable keys are opaque strings and are not JWTs.
      }
    }
    return null;
  }

  Future<void> _disconnect() async {
    setState(() => _saving = true);
    if (_session != null) {
      await ref
          .read(supabaseAuthServiceProvider)
          .signOut(
            projectUrl: _savedUrl,
            publicKey: _savedPublicKey,
            accessToken: _session?.accessToken,
          );
    }
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(kSupabaseUrlKey);
    await preferences.remove(kSupabasePublicKey);
    await preferences.remove(kSupabaseLastConnectionKey);
    await SupabaseAuthService.clearSession(preferences);
    ref.invalidate(supabaseConfigProvider);
    if (mounted) {
      setState(() {
        _urlController.clear();
        _publicKeyController.clear();
        _savedUrl = '';
        _savedPublicKey = '';
        _session = null;
        _authMessage = null;
        _lastSuccessfulCheck = null;
        _connectionMessage = 'Connection configuration cleared.';
        _saving = false;
      });
    }
  }

  Future<void> _confirmDeleteData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete local data?'),
        content: const Text(
          'This permanently removes your local workspaces, projects, tasks, comments, and saved Supabase configuration.',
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

    setState(() => _saving = true);
    await ref.read(localDatabaseProvider).clearLocalData();
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(kSupabaseUrlKey);
    await preferences.remove(kSupabasePublicKey);
    await preferences.remove(kSupabaseLastConnectionKey);
    await SupabaseAuthService.clearSession(preferences);
    ref.invalidate(supabaseConfigProvider);
    ref.read(activeWorkspaceIdProvider.notifier).select(null);
    invalidateWorkspaceData(ref);
    if (mounted) {
      setState(() {
        _urlController.clear();
        _publicKeyController.clear();
        _savedUrl = '';
        _savedPublicKey = '';
        _session = null;
        _authMessage = null;
        _lastSuccessfulCheck = null;
        _connectionMessage = null;
        _saving = false;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Local data deleted.')));
    }
  }

  void _showMessage(String message) {
    setState(() => _connectionMessage = message);
  }

  Widget _buildSupabaseAccountCard(BuildContext context, TaskspacePalette p) {
    final session = _session;
    return FlatCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Supabase account',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          if (session == null) ...[
            Text(
              'Sign in or create an account in your Supabase project to get your member UUID and unlock online workspaces.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              selected: {_isSignUpMode},
              onSelectionChanged: (selection) => setState(() {
                _isSignUpMode = selection.first;
                _authMessage = null;
              }),
              segments: const [
                ButtonSegment(value: false, label: Text('Sign in')),
                ButtonSegment(value: true, label: Text('Create account')),
              ],
            ),
            const SizedBox(height: 14),
            if (_isSignUpMode) ...[
              TextField(
                controller: _displayNameController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Display name',
                  hintText: 'Your name for teammates',
                ),
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'Email',
                hintText: 'you@example.com',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _passwordController,
              obscureText: !_showPassword,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                labelText: 'Password',
                helperText: _isSignUpMode
                    ? 'Minimum 6 characters.'
                    : null,
                suffixIcon: IconButton(
                  tooltip: _showPassword ? 'Hide password' : 'Show password',
                  onPressed: () =>
                      setState(() => _showPassword = !_showPassword),
                  icon: Icon(
                    _showPassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: _authBusy ? null : _submitAuth,
              child: Text(
                _authBusy
                    ? (_isSignUpMode ? 'Creating account…' : 'Signing in…')
                    : (_isSignUpMode ? 'Create account' : 'Sign in'),
              ),
            ),
            if (_authMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                _authMessage!,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: _authMessageIsError ? p.negative : p.positive,
                ),
              ),
            ],
          ] else ...[
            Text(
              'Signed in as ${session.displayName}${session.email.isNotEmpty ? ' (${session.email})' : ''}.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            Text(
              'Your Supabase UUID',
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
                onPressed: _authBusy ? null : _signOut,
                icon: const Icon(Icons.logout_rounded, size: 17),
                label: Text(_authBusy ? 'Signing out…' : 'Sign out'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _submitAuth() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (email.isEmpty || !email.contains('@')) {
      setState(() {
        _authMessage = 'Enter a valid email address.';
        _authMessageIsError = true;
      });
      return;
    }
    if (password.length < 6) {
      setState(() {
        _authMessage = 'Password must be at least 6 characters.';
        _authMessageIsError = true;
      });
      return;
    }

    setState(() {
      _authBusy = true;
      _authMessage = null;
      _authMessageIsError = false;
    });

    final authService = ref.read(supabaseAuthServiceProvider);
    try {
      if (_isSignUpMode) {
        final result = await authService.signUp(
          projectUrl: _savedUrl,
          publicKey: _savedPublicKey,
          email: email,
          password: password,
          displayName: _displayNameController.text,
        );
        ref.invalidate(supabaseConfigProvider);
        if (result.session != null) {
          final updatedConfig = SupabaseConfig(
            projectUrl: _savedUrl,
            publicKey: _savedPublicKey,
            session: result.session,
          );
          await ref
              .read(supabaseRemoteServiceProvider)
              .syncOnlineWorkspacesAndNotifications(
                config: updatedConfig,
                db: ref.read(localDatabaseProvider),
              );
          invalidateWorkspaceData(ref);
        }
        if (!mounted) return;
        setState(() {
          _authBusy = false;
          if (result.session != null) {
            _session = result.session;
            _passwordController.clear();
            _authMessage = null;
          } else {
            _authMessage =
                'Account created. Confirm your email in Supabase, then sign in.';
            _authMessageIsError = false;
            _isSignUpMode = false;
          }
        });
      } else {
        final session = await authService.signIn(
          projectUrl: _savedUrl,
          publicKey: _savedPublicKey,
          email: email,
          password: password,
        );
        ref.invalidate(supabaseConfigProvider);
        final updatedConfig = SupabaseConfig(
          projectUrl: _savedUrl,
          publicKey: _savedPublicKey,
          session: session,
        );
        await ref
            .read(supabaseRemoteServiceProvider)
            .syncOnlineWorkspacesAndNotifications(
              config: updatedConfig,
              db: ref.read(localDatabaseProvider),
            );
        invalidateWorkspaceData(ref);
        if (!mounted) return;
        setState(() {
          _authBusy = false;
          _session = session;
          _passwordController.clear();
          _authMessage = null;
        });
      }
    } on SupabaseAuthException catch (error) {
      if (!mounted) return;
      setState(() {
        _authBusy = false;
        _authMessage = error.message;
        _authMessageIsError = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _authBusy = false;
        _authMessage = 'Authentication failed: $error';
        _authMessageIsError = true;
      });
    }
  }

  Future<void> _signOut() async {
    setState(() => _authBusy = true);
    await ref
        .read(supabaseAuthServiceProvider)
        .signOut(
          projectUrl: _savedUrl,
          publicKey: _savedPublicKey,
          accessToken: _session?.accessToken,
        );
    ref.invalidate(supabaseConfigProvider);
    if (!mounted) return;
    setState(() {
      _session = null;
      _authBusy = false;
      _authMessage = 'Signed out.';
      _authMessageIsError = false;
    });
  }
}
