import 'package:eme_app_sdk/eme_app_sdk.dart' show LibraryCollectionModel;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ph.dart';
import '../../providers/groups_provider.dart';
import '../../widgets/app_table.dart';
import '../../widgets/list_detail_layout.dart';
import '../../widgets/list_tools.dart';
import '../../widgets/page_header.dart';
import '../../widgets/states.dart';
import 'goals_view.dart';
import 'group_chat.dart';
import 'group_form_page.dart' show groupPath;
import 'group_logo.dart';
import 'group_panel.dart';

/// What is open of a group.
enum GroupView { chat, details, goals }

/// The user's groups. `/groups/<id>` opens the chat of one, and
/// `/groups/<id>/details` and `/groups/<id>/goals` a page on top of that.
class GroupsPage extends StatelessWidget {
  const GroupsPage({super.key, this.selectedId, this.view = GroupView.chat});

  final String? selectedId;
  final GroupView view;

  @override
  Widget build(BuildContext context) {
    final id = selectedId;
    final wide = isWideLayout(context);
    final list = _GroupList(selectedId: id, compact: wide && id != null);
    // The chat stays alive below the other pages.
    final detail = id == null
        ? null
        : IndexedStack(
            key: ValueKey(id),
            index: view == GroupView.chat ? 0 : 1,
            sizing: StackFit.expand,
            children: [
              GroupChatView(groupId: id),
              switch (view) {
                GroupView.chat => const SizedBox.shrink(),
                GroupView.details => GroupPanel(groupId: id),
                GroupView.goals => GoalsView(groupId: id),
              },
            ],
          );
    if (!wide) return ListDetailLayout(list: list, detail: detail);
    return LayoutBuilder(
      builder: (_, constraints) => Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The same widget at both widths, so the list keeps its state.
          SizedBox(
            width: detail == null ? constraints.maxWidth : 320,
            child: list,
          ),
          if (detail != null) ...[
            const VerticalDivider(width: 1),
            Expanded(child: detail),
          ],
        ],
      ),
    );
  }
}

class _GroupList extends ConsumerStatefulWidget {
  const _GroupList({required this.selectedId, required this.compact});

  final String? selectedId;

  /// Beside an opened group, with less room.
  final bool compact;

  @override
  ConsumerState<_GroupList> createState() => _GroupListState();
}

class _GroupListState extends ConsumerState<_GroupList> {
  String _query = '';

  bool _matches(LibraryCollectionModel group) =>
      '${group.name}\n${group.displayDescription}'.toLowerCase().contains(
        _query.trim().toLowerCase(),
      );

  @override
  Widget build(BuildContext context) {
    final loaded = ref.watch(groupsProvider);
    void create() => context.go('/groups/new');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Groups',
          onRefresh: () => ref.invalidate(groupsProvider),
          actions: [
            if (widget.compact || MediaQuery.sizeOf(context).width < 480)
              IconButton.filled(
                onPressed: create,
                icon: const Icon(Ph.plus, size: 20),
                tooltip: 'New group',
              )
            else
              FilledButton.icon(
                onPressed: create,
                icon: const Icon(Ph.plus, size: 18),
                label: const Text('New group'),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SearchField(
            hint: 'Search name or description',
            initialText: '',
            onChanged: (text) => setState(() => _query = text),
          ),
        ),
        Expanded(
          child: loaded.when(
            skipLoadingOnReload: true,
            loading: () => const LoadingState(),
            error: (e, _) => ErrorState(
              title: 'Could not load groups',
              error: e,
              onRetry: () => ref.invalidate(groupsProvider),
            ),
            data: (all) {
              final groups = all.where(_matches).toList();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ResultCount(
                    text: groups.length == 1
                        ? '1 group'
                        : '${groups.length} groups',
                    loading: loaded.isLoading,
                  ),
                  Expanded(
                    child: groups.isEmpty
                        ? EmptyState(
                            icon: Ph.usersThree,
                            title: all.isEmpty
                                ? 'No groups yet'
                                : 'No groups found',
                            message: all.isEmpty
                                ? 'Groups you create or are added to show up here.'
                                : 'Try another search.',
                          )
                        : _rows(context, groups),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _rows(BuildContext context, List<LibraryCollectionModel> groups) {
    void open(LibraryCollectionModel group) => context.go(groupPath(group.id));

    if (widget.compact || !isWideLayout(context)) {
      return ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        itemCount: groups.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (_, i) {
          final group = groups[i];
          final members = group.team.length;
          return Card(
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              selected: widget.compact && group.id == widget.selectedId,
              selectedTileColor: Theme.of(context)
                  .colorScheme
                  .surfaceContainerHigh,
              onTap: () => open(group),
              leading: LogoImage.of(group, size: 40),
              title: Text(
                group.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(members == 1 ? '1 member' : '$members members'),
            ),
          );
        },
      );
    }

    return AppTable<LibraryCollectionModel>(
      rows: groups,
      isSelected: (g) => g.id == widget.selectedId,
      onTap: open,
      columns: [
        AppColumn(
          label: 'Name',
          flex: 3,
          cell: (g) => Row(
            children: [
              LogoImage.of(g),
              const SizedBox(width: 12),
              Expanded(child: TextCell(g.name, strong: true)),
            ],
          ),
        ),
        AppColumn(
          label: 'Description',
          flex: 4,
          minTableWidth: 560,
          cell: (g) => TextCell(g.displayDescription.replaceAll('\n', ' ')),
        ),
        AppColumn(
          label: 'Members',
          flex: 1,
          cell: (g) => TextCell('${g.team.length}'),
        ),
      ],
    );
  }
}
