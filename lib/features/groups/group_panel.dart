import 'package:eme_app_sdk/eme_app_sdk.dart'
    show LibraryCollectionModel, ProjectTeamMember, currentUserProvider;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ph.dart';
import '../../providers/groups_provider.dart';
import '../../widgets/list_detail_layout.dart';
import '../../widgets/states.dart';
import 'add_members_dialog.dart';
import 'group_form_page.dart' show groupDetailsPath, groupPath;
import 'group_logo.dart';

/// One group: its details and its members.
class GroupPanel extends ConsumerWidget {
  const GroupPanel({super.key, required this.groupId});

  final String groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void close() => context.go(groupPath(groupId));
    final groups = ref.watch(groupsProvider);
    final group = groups.value?.where((g) => g.id == groupId).firstOrNull;
    if (group == null) {
      return Column(
        children: [
          DetailHeader(
            title: 'Group',
            backTooltip: 'Back to the chat',
            onClose: close,
          ),
          const Divider(),
          Expanded(
            child: groups.isLoading
                ? const LoadingState()
                : groups.hasError
                ? ErrorState(
                    title: 'Could not load this group',
                    error: groups.error!,
                    onRetry: () => ref.invalidate(groupsProvider),
                  )
                : const EmptyState(
                    icon: Ph.usersThree,
                    title: 'You are not in this group',
                  ),
          ),
        ],
      );
    }

    final theme = Theme.of(context);
    // As the server decides it in updateTeamMember.
    final canRemove =
        group.isOwnedBy(ref.watch(currentUserProvider)?.username) ||
        ref.read(groupsProvider.notifier).canEditAllMembers;
    return Column(
      children: [
        DetailHeader(
          title: group.name,
          backTooltip: 'Back to the chat',
          onClose: close,
        ),
        const Divider(),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Row(
                children: [
                  LogoImage.of(group, size: 72),
                  const Spacer(),
                  OutlinedButton.icon(
                    onPressed: () =>
                        context.go('${groupDetailsPath(groupId)}/edit'),
                    icon: const Icon(Ph.pencilSimple, size: 18),
                    label: const Text('Edit'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              DetailField(
                label: 'Description',
                value: group.displayDescription,
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Members (${group.team.length})',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) => AddMembersDialog(groupId: groupId),
                    ),
                    icon: const Icon(Ph.userPlus, size: 18),
                    label: const Text('Add people'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              for (final member in group.team)
                _MemberTile(group: group, member: member, canRemove: canRemove),
            ],
          ),
        ),
      ],
    );
  }
}

class _MemberTile extends ConsumerWidget {
  const _MemberTile({
    required this.group,
    required this.member,
    required this.canRemove,
  });

  final LibraryCollectionModel group;
  final ProjectTeamMember member;
  final bool canRemove;

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final groups = ref.read(groupsProvider.notifier);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Remove ${member.displayName}?'),
        content: Text('They will no longer be in ${group.name}.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await groups.removeMember(group.id, member.memberId!);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Could not remove: $e')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final email = member.email ?? '';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Ph.userCircle, size: 28),
      title: Text(
        member.displayName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: email.isEmpty
          ? null
          : Text(email, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: group.isOwnedBy(member.userId)
          ? const Text('Owner')
          : !canRemove || member.memberId == null
          ? null
          : IconButton(
              tooltip: 'Remove ${member.displayName}',
              onPressed: () => _remove(context, ref),
              icon: const Icon(Ph.x, size: 18),
            ),
    );
  }
}
