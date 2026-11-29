import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../data/local_database.dart';
import '../data/supabase_config.dart';
import '../data/supabase_remote_service.dart';
import 'flat_components.dart';
import 'theme.dart';

class MembersPage extends ConsumerWidget {
  const MembersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workspaceAsync = ref.watch(currentWorkspaceProvider);
    final membersAsync = ref.watch(membersProvider);
    final supabaseConfig = ref.watch(supabaseConfigProvider).asData?.value;
    final supabaseAuthenticated = supabaseConfig?.isAuthenticated ?? false;
    final isOnlineWorkspace = workspaceAsync.asData?.value.isOnline ?? false;
    final canAddMembers = isOnlineWorkspace && supabaseAuthenticated;
    final p = context.palette;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Members',
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              workspaceAsync.when(
                                data: (ws) => !ws.isOnline
                                    ? 'Local workspace — only you have access. Adding members is only available in online workspaces.'
                                    : supabaseAuthenticated
                                    ? 'Online workspace members in ${ws.name}. Add teammates using their Supabase UUID.'
                                    : 'Sign in to your Supabase account in Settings to add members to this online workspace.',
                                loading: () => 'Workspace members.',
                                error: (_, _) => 'Workspace members.',
                              ),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      if (canAddMembers) ...[
                        const SizedBox(width: 12),
                        FilledButton.icon(
                          onPressed: () => _openAddMemberDialog(context, ref),
                          icon: const Icon(Icons.person_add_outlined, size: 19),
                          label: const Text('Add member'),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 18),
                  Expanded(
                    child: membersAsync.when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (error, _) => Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('Could not load workspace members.'),
                            TextButton(
                              onPressed: () => ref.invalidate(membersProvider),
                              child: const Text('Try again'),
                            ),
                          ],
                        ),
                      ),
                      data: (members) {
                        final ownerCount = members
                            .where((m) => m.role == 'owner')
                            .length;
                        return ListView.separated(
                          itemCount: members.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final member = members[index];
                            final isLastOwner =
                                member.role == 'owner' && ownerCount <= 1;
                            final badgeColor =
                                TaskspaceTheme.categoryColors[index %
                                    TaskspaceTheme.categoryColors.length];
                            return FlatCard(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              child: Row(
                                children: [
                                  FlatIconBadge.text(
                                    label: _initials(member.displayName),
                                    color: badgeColor,
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          member.displayName,
                                          style: Theme.of(
                                            context,
                                          ).textTheme.titleMedium,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Joined ${MaterialLocalizations.of(context).formatMediumDate(member.joinedAt)}',
                                          style: Theme.of(
                                            context,
                                          ).textTheme.bodySmall,
                                        ),
                                        if (isOnlineWorkspace) ...[
                                          const SizedBox(height: 4),
                                          Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  member.userId,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .labelSmall
                                                      ?.copyWith(
                                                        fontFamily: 'monospace',
                                                        color: p.textSecondary,
                                                      ),
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              InkWell(
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                                onTap: () {
                                                  Clipboard.setData(
                                                    ClipboardData(
                                                      text: member.userId,
                                                    ),
                                                  );
                                                  ScaffoldMessenger.of(
                                                    context,
                                                  ).showSnackBar(
                                                    const SnackBar(
                                                      content: Text(
                                                        'Copied member UUID',
                                                      ),
                                                      duration: Duration(
                                                        seconds: 2,
                                                      ),
                                                    ),
                                                  );
                                                },
                                                child: Padding(
                                                  padding: const EdgeInsets.all(
                                                    2,
                                                  ),
                                                  child: Icon(
                                                    Icons.copy_rounded,
                                                    size: 14,
                                                    color: p.textSecondary,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: p.subtleSurface,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: DropdownButtonHideUnderline(
                                      child: DropdownButton<String>(
                                        value: member.role,
                                        isDense: true,
                                        borderRadius: BorderRadius.circular(14),
                                        items: kMemberRoles
                                            .map(
                                              (role) => DropdownMenuItem(
                                                value: role,
                                                child: Text(
                                                  memberRoleLabel(role),
                                                  style: Theme.of(
                                                    context,
                                                  ).textTheme.labelMedium,
                                                ),
                                              ),
                                            )
                                            .toList(),
                                        onChanged: isLastOwner
                                            ? null
                                            : (role) async {
                                                if (role == null) return;
                                                await ref
                                                    .read(localDatabaseProvider)
                                                    .updateMemberRole(
                                                      workspaceId:
                                                          member.workspaceId,
                                                      userId: member.userId,
                                                      role: role,
                                                    );
                                                if (isOnlineWorkspace &&
                                                    supabaseConfig != null &&
                                                    supabaseConfig
                                                        .isAuthenticated) {
                                                  unawaited(
                                                    ref
                                                        .read(
                                                          supabaseRemoteServiceProvider,
                                                        )
                                                        .updateRemoteMemberRole(
                                                          config:
                                                              supabaseConfig,
                                                          workspaceId: member
                                                              .workspaceId,
                                                          userId: member.userId,
                                                          role: role,
                                                        ),
                                                  );
                                                }
                                                ref.invalidate(membersProvider);
                                              },
                                      ),
                                    ),
                                  ),
                                  if (!isLastOwner) ...[
                                    const SizedBox(width: 6),
                                    IconButton(
                                      tooltip: 'Remove member',
                                      onPressed: () =>
                                          _removeMember(context, ref, member),
                                      icon: Icon(
                                        Icons.person_remove_outlined,
                                        size: 19,
                                        color: p.textSecondary,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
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

  Future<void> _openAddMemberDialog(BuildContext context, WidgetRef ref) async {
    final workspace = await ref.read(currentWorkspaceProvider.future);
    final supabaseConfig = await ref.read(supabaseConfigProvider.future);
    if (!context.mounted ||
        !workspace.isOnline ||
        !supabaseConfig.isAuthenticated) {
      return;
    }
    final uuidController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    var role = 'member';
    var submitting = false;
    String? submitError;

    final addedName = await showDialog<String?>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Invite member by UUID'),
          content: SizedBox(
            width: 420,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: uuidController,
                    autofocus: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: const InputDecoration(
                      labelText: 'Supabase User UUID',
                      hintText: 'xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx',
                      helperText:
                          'Their display name is fetched automatically from Supabase.',
                    ),
                    validator: (value) {
                      final trimmed = (value ?? '').trim();
                      if (trimmed.isEmpty) {
                        return 'Enter a member UUID.';
                      }
                      if (!Uuid.isValidUUID(fromString: trimmed)) {
                        return 'Enter a valid UUID (e.g. 550e8400-e29b-41d4-a716-446655440000).';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: role,
                    decoration: const InputDecoration(labelText: 'Role'),
                    items: kMemberRoles
                        .map(
                          (r) => DropdownMenuItem(
                            value: r,
                            child: Text(memberRoleLabel(r)),
                          ),
                        )
                        .toList(),
                    onChanged: submitting
                        ? null
                        : (value) => setState(() => role = value!),
                  ),
                  if (submitError != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      submitError!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: context.palette.negative,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting
                  ? null
                  : () => Navigator.of(context).pop(null),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: submitting
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      setState(() {
                        submitting = true;
                        submitError = null;
                      });
                      try {
                        final remoteName = await ref
                            .read(supabaseRemoteServiceProvider)
                            .inviteMemberByUuid(
                              config: supabaseConfig,
                              workspace: workspace,
                              userId: uuidController.text,
                              role: role,
                            );
                        await ref
                            .read(localDatabaseProvider)
                            .addMemberByUuid(
                              workspaceId: workspace.id,
                              userId: uuidController.text,
                              displayName: remoteName,
                              role: role,
                            );
                        if (context.mounted) {
                          Navigator.of(context).pop(remoteName);
                        }
                      } on SupabaseRemoteException catch (e) {
                        setState(() {
                          submitting = false;
                          submitError = e.message;
                        });
                      } on StateError catch (e) {
                        setState(() {
                          submitting = false;
                          submitError = e.message;
                        });
                      } on ArgumentError catch (e) {
                        setState(() {
                          submitting = false;
                          submitError = '${e.message}';
                        });
                      }
                    },
              child: Text(submitting ? 'Inviting…' : 'Invite member'),
            ),
          ],
        ),
      ),
    );
    uuidController.dispose();
    if (addedName != null) {
      ref.invalidate(membersProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Invited $addedName and sent a workspace notification.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _removeMember(
    BuildContext context,
    WidgetRef ref,
    MemberRecord member,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove member?'),
        content: Text(
          '${member.displayName} will be removed from this workspace and unassigned from its tasks.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: context.palette.negative,
              foregroundColor: Colors.white,
            ),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref
        .read(localDatabaseProvider)
        .removeMember(workspaceId: member.workspaceId, userId: member.userId);
    final config = await ref.read(supabaseConfigProvider.future);
    if (config.isAuthenticated) {
      unawaited(
        ref
            .read(supabaseRemoteServiceProvider)
            .removeRemoteMember(
              config: config,
              workspaceId: member.workspaceId,
              userId: member.userId,
            ),
      );
    }
    invalidateWorkspaceData(ref);
  }
}

String _initials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) {
    return parts.first.characters.take(2).toString().toUpperCase();
  }
  return '${parts.first.characters.first}${parts.last.characters.first}'
      .toUpperCase();
}
