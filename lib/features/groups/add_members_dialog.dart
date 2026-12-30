import 'package:eme_app_sdk/eme_app_sdk.dart' show EmeProfileModel;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ph.dart';
import '../../providers/groups_provider.dart';
import '../../widgets/list_tools.dart';
import '../../widgets/states.dart';

/// Finds users and adds them to a group, one tap each.
class AddMembersDialog extends ConsumerStatefulWidget {
  const AddMembersDialog({super.key, required this.groupId});

  final String groupId;

  @override
  ConsumerState<AddMembersDialog> createState() => _AddMembersDialogState();
}

class _AddMembersDialogState extends ConsumerState<AddMembersDialog> {
  String _query = '';
  final _adding = <String>{};
  final _added = <String>{};
  String? _error;

  Future<void> _add(String userId) async {
    setState(() {
      _adding.add(userId);
      _error = null;
    });
    String? error;
    try {
      await ref.read(groupsProvider.notifier).addMember(widget.groupId, userId);
    } catch (e) {
      error = '$e';
    }
    if (!mounted) return;
    setState(() {
      _adding.remove(userId);
      error == null ? _added.add(userId) : _error = 'Could not add: $error';
    });
  }

  @override
  Widget build(BuildContext context) {
    final search = (groupId: widget.groupId, query: _query);
    final error = _error;
    return AlertDialog(
      title: const Text('Add people'),
      content: SizedBox(
        width: 440,
        height: 420,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SearchField(
              hint: 'Search name or email',
              initialText: '',
              onChanged: (text) => setState(() => _query = text.trim()),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  error,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: 8),
            Expanded(
              child: ref
                  .watch(groupCandidatesProvider(search))
                  .when(
                    loading: () => const LoadingState(),
                    error: (e, _) => ErrorState(
                      title: 'Could not load users',
                      error: e,
                      onRetry: () =>
                          ref.invalidate(groupCandidatesProvider(search)),
                    ),
                    data: (users) => users.isEmpty
                        ? const EmptyState(
                            icon: Ph.users,
                            title: 'No users found',
                            message: 'Members of this group are not listed.',
                          )
                        : ListView.builder(
                            itemCount: users.length,
                            itemBuilder: (_, i) => _tile(users[i]),
                          ),
                  ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Done'),
        ),
      ],
    );
  }

  Widget _tile(EmeProfileModel user) {
    final id = user.username;
    final email = user.subtitle ?? '';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(user.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: email.isEmpty || email == user.name
          ? null
          : Text(email, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: _added.contains(id)
          ? const Icon(Ph.check, size: 20, semanticLabel: 'Added')
          : IconButton(
              tooltip: 'Add ${user.name}',
              onPressed: _adding.contains(id) ? null : () => _add(id),
              icon: BusyIcon(Ph.userPlus, busy: _adding.contains(id)),
            ),
    );
  }
}
