import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/local_database.dart';

class MembersPage extends ConsumerWidget {
  const MembersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workspaceAsync = ref.watch(currentWorkspaceProvider);
    final membersAsync = ref.watch(membersProvider);
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 30, 28, 24),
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
                            const SizedBox(height: 5),
                            Text(
                              workspaceAsync.when(
                                data: (ws) =>
                                    'Local collaborators in ${ws.name}. Assign tasks to anyone listed here.',
                                loading: () => 'Workspace members.',
                                error: (_, _) => 'Workspace members.',
                              ),
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(color: colors.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: () => _openAddMemberDialog(context, ref),
                        icon: const Icon(Icons.person_add_outlined, size: 19),
                        label: const Text('Add member'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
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
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final member = members[index];
                            final isLastOwner =
                                member.role == 'owner' && ownerCount <= 1;
                            return Card(
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 6,
                                ),
                                leading: CircleAvatar(
                                  backgroundColor:
                                      colors.primaryContainer,
                                  foregroundColor:
                                      colors.onPrimaryContainer,
                                  child: Text(
                                    _initials(member.displayName),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                                title: Text(member.displayName),
                                subtitle: Text(
                                  'Joined ${MaterialLocalizations.of(context).formatMediumDate(member.joinedAt)}',
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: colors.onSurfaceVariant,
                                      ),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    DropdownButtonHideUnderline(
                                      child: DropdownButton<String>(
                                        value: member.role,
                                        borderRadius: BorderRadius.circular(10),
                                        items: kMemberRoles
                                            .map(
                                              (role) => DropdownMenuItem(
                                                value: role,
                                                child: Text(
                                                  memberRoleLabel(role),
                                                  style: Theme.of(
                                                    context,
                                                  ).textTheme.bodySmall,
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
                                                ref.invalidate(membersProvider);
                                              },
                                      ),
                                    ),
                                    if (!isLastOwner) ...[
                                      const SizedBox(width: 4),
                                      IconButton(
                                        tooltip: 'Remove member',
                                        onPressed: () => _removeMember(
                                          context,
                                          ref,
                                          member,
                                        ),
                                        icon: const Icon(
                                          Icons.person_remove_outlined,
                                          size: 19,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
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
    if (!context.mounted) return;
    final nameController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    var role = 'member';

    final added = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Add local member'),
          content: SizedBox(
            width: 400,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameController,
                    autofocus: true,
                    maxLength: 80,
                    decoration: const InputDecoration(
                      labelText: 'Name',
                      hintText: 'Classmate or teammate name',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Enter a member name.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: role,
                    decoration: const InputDecoration(
                      labelText: 'Role',
                      border: OutlineInputBorder(),
                    ),
                    items: kMemberRoles
                        .map(
                          (r) => DropdownMenuItem(
                            value: r,
                            child: Text(memberRoleLabel(r)),
                          ),
                        )
                        .toList(),
                    onChanged: (value) => setState(() => role = value!),
                  ),
                ],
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
                    .addLocalMember(
                      workspaceId: workspace.id,
                      displayName: nameController.text,
                      role: role,
                    );
                if (context.mounted) Navigator.of(context).pop(true);
              },
              child: const Text('Add member'),
            ),
          ],
        ),
      ),
    );
    nameController.dispose();
    if (added == true) {
      ref.invalidate(membersProvider);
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
          FilledButton.tonal(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref
        .read(localDatabaseProvider)
        .removeMember(workspaceId: member.workspaceId, userId: member.userId);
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
  if (parts.length == 1) return parts.first.characters.take(2).toString().toUpperCase();
  return '${parts.first.characters.first}${parts.last.characters.first}'
      .toUpperCase();
}
