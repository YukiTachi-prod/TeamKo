import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/local_database.dart';
import '../data/supabase_config.dart';
import '../data/supabase_remote_service.dart';
import 'flat_components.dart';
import 'theme.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _displayNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isSignUpMode = false;
  bool _showPassword = false;
  bool _busy = false;
  String? _statusMessage;
  bool _statusIsError = false;

  bool get _isMobilePlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  void dispose() {
    _displayNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || !email.contains('@')) {
      setState(() {
        _statusMessage = 'Enter a valid email address.';
        _statusIsError = true;
      });
      return;
    }
    if (password.length < 6) {
      setState(() {
        _statusMessage = 'Password must be at least 6 characters.';
        _statusIsError = true;
      });
      return;
    }

    setState(() {
      _busy = true;
      _statusMessage = null;
      _statusIsError = false;
    });

    final authService = ref.read(supabaseAuthServiceProvider);
    try {
      if (_isSignUpMode) {
        final result = await authService.signUp(
          email: email,
          password: password,
          displayName: _displayNameController.text,
        );
        if (result.session != null) {
          final updatedConfig = SupabaseConfig(session: result.session);
          try {
            await ref
                .read(supabaseRemoteServiceProvider)
                .syncOnlineWorkspacesAndNotifications(
                  config: updatedConfig,
                  db: ref.read(localDatabaseProvider),
                );
            invalidateWorkspaceData(ref);
          } catch (_) {
            // Allow sign-in to complete even if initial workspace sync fails.
          }
          ref.invalidate(supabaseConfigProvider);
          if (!mounted) return;
          setState(() => _busy = false);
        } else {
          if (!mounted) return;
          setState(() {
            _busy = false;
            _isSignUpMode = false;
            _statusMessage =
                'Account created. Confirm your email, then sign in.';
            _statusIsError = false;
          });
        }
      } else {
        final session = await authService.signIn(
          email: email,
          password: password,
        );
        final updatedConfig = SupabaseConfig(session: session);
        try {
          await ref
              .read(supabaseRemoteServiceProvider)
              .syncOnlineWorkspacesAndNotifications(
                config: updatedConfig,
                db: ref.read(localDatabaseProvider),
              );
          invalidateWorkspaceData(ref);
        } catch (_) {
          // Allow sign-in to complete even if initial workspace sync fails.
        }
        ref.invalidate(supabaseConfigProvider);
        if (!mounted) return;
        setState(() => _busy = false);
      }
    } on SupabaseAuthException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _statusMessage = error.message;
        _statusIsError = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _statusMessage = 'Authentication failed: $error';
        _statusIsError = true;
      });
    }
  }

  Future<void> _enterOfflineMode() async {
    setState(() {
      _busy = true;
      _statusMessage = null;
      _statusIsError = false;
    });
    try {
      await ref.read(supabaseAuthServiceProvider).enterOfflineMode();
      ref.invalidate(supabaseConfigProvider);
      if (!mounted) return;
      setState(() => _busy = false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _statusMessage = 'Could not enter offline mode: $error';
        _statusIsError = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 28,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: FlatCard(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const FlatIconBadge(
                              icon: Icons.check_box_outlined,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const EyebrowText('WORKSPACE ACCESS'),
                                  const SizedBox(height: 2),
                                  Text('TeamKo', style: textTheme.titleLarge),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _isSignUpMode
                              ? 'Create an account to sync your workspaces.'
                              : 'Sign in with your email and password.',
                          style: textTheme.bodySmall,
                        ),
                        const SizedBox(height: 20),
                        SegmentedButton<bool>(
                          showSelectedIcon: false,
                          selected: {_isSignUpMode},
                          onSelectionChanged: _busy
                              ? null
                              : (selection) => setState(() {
                                  _isSignUpMode = selection.first;
                                  _statusMessage = null;
                                }),
                          segments: const [
                            ButtonSegment(
                              value: false,
                              label: Text('Sign in'),
                            ),
                            ButtonSegment(
                              value: true,
                              label: Text('Create account'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        if (_isSignUpMode) ...[
                          TextField(
                            controller: _displayNameController,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            enabled: !_busy,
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
                          textInputAction: TextInputAction.next,
                          autocorrect: false,
                          enabled: !_busy,
                          autofillHints: const [AutofillHints.email],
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
                          enabled: !_busy,
                          textInputAction: TextInputAction.done,
                          autofillHints: _isSignUpMode
                              ? const [AutofillHints.newPassword]
                              : const [AutofillHints.password],
                          onSubmitted: (_) {
                            if (!_busy) _submit();
                          },
                          decoration: InputDecoration(
                            labelText: 'Password',
                            helperText: _isSignUpMode
                                ? 'Minimum 6 characters.'
                                : null,
                            suffixIcon: IconButton(
                              tooltip: _showPassword
                                  ? 'Hide password'
                                  : 'Show password',
                              onPressed: () => setState(
                                () => _showPassword = !_showPassword,
                              ),
                              icon: Icon(
                                _showPassword
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                size: 18,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        FilledButton(
                          onPressed: _busy ? null : _submit,
                          child: _busy
                              ? SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: p.accentForeground,
                                  ),
                                )
                              : Text(
                                  _isSignUpMode ? 'Create account' : 'Sign in',
                                ),
                        ),
                        if (_statusMessage != null) ...[
                          const SizedBox(height: 14),
                          Builder(
                            builder: (context) {
                              final tone = _statusIsError
                                  ? p.errorTone
                                  : p.successTone;
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: tone.background,
                                  borderRadius: BorderRadius.circular(
                                    TaskspaceTheme.controlRadius,
                                  ),
                                  border: Border.all(color: tone.border),
                                ),
                                child: Text(
                                  _statusMessage!,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: tone.foreground,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (_isMobilePlatform)
              Positioned(
                right: 20,
                bottom: 16,
                child: GestureDetector(
                  onTap: _busy ? null : _enterOfflineMode,
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 6,
                    ),
                    child: Text(
                      'Use Offline mode',
                      style: textTheme.bodySmall?.copyWith(
                        color: p.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
