import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ph.dart';
import '../../providers/goals_provider.dart';
import '../../widgets/list_detail_layout.dart';
import '../../widgets/states.dart';
import 'goal_card.dart';
import 'group_form_page.dart' show groupGoalsPath, groupPath;

/// All goals of a group: the open ones, or the completed ones.
class GoalsView extends ConsumerStatefulWidget {
  const GoalsView({super.key, required this.groupId});

  final String groupId;

  @override
  ConsumerState<GoalsView> createState() => _GoalsViewState();
}

class _GoalsViewState extends ConsumerState<GoalsView> {
  bool _completed = false;

  @override
  Widget build(BuildContext context) {
    final id = widget.groupId;
    final provider = goalsProvider((groupId: id, completed: _completed));
    final loaded = ref.watch(provider);
    void create() => context.go('${groupGoalsPath(id)}/new');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DetailHeader(
          title: 'Goals',
          backTooltip: 'Back to the chat',
          onClose: () => context.go(groupPath(id)),
        ),
        const Divider(),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Wrap(
                children: [
                  SegmentedButton<bool>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: false, label: Text('Open')),
                      ButtonSegment(value: true, label: Text('Completed')),
                    ],
                    selected: {_completed},
                    onSelectionChanged: (value) =>
                        setState(() => _completed = value.single),
                  ),
                  IconButton(
                    onPressed: () => ref.invalidate(goalsProvider),
                    icon: const Icon(Ph.arrowsClockwise, size: 20),
                    tooltip: 'Refresh goals',
                  ),
                ],
              ),
              if (loaded.value?.canEdit ?? false)
                FilledButton.icon(
                  onPressed: create,
                  icon: const Icon(Ph.plus, size: 18),
                  label: const Text('New goal'),
                ),
            ],
          ),
        ),
        Expanded(
          child: loaded.when(
            skipLoadingOnReload: true,
            loading: () => const LoadingState(),
            error: (e, _) => ErrorState(
              title: 'Could not load the goals',
              error: e,
              onRetry: () => ref.invalidate(provider),
            ),
            data: (list) => list.goals.isEmpty
                ? EmptyState(
                    icon: Ph.flag,
                    title: _completed ? 'No completed goals' : 'No open goals',
                    message: _completed || !list.canEdit
                        ? null
                        : 'Add one here, or flag a message in the chat.',
                  )
                : ListView.separated(
                    key: ValueKey(_completed),
                    padding: const EdgeInsets.all(16),
                    itemCount: list.goals.length + (list.hasMore ? 1 : 0),
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (_, i) => i == list.goals.length
                        ? Center(
                            child: OutlinedButton(
                              onPressed: loaded.isLoading
                                  ? null
                                  : ref.read(provider.notifier).loadMore,
                              child: Text(
                                loaded.isLoading ? 'Loading…' : 'More goals',
                              ),
                            ),
                          )
                        : Align(
                            alignment: Alignment.topLeft,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 760),
                              child: GoalCard(
                                key: ValueKey(list.goals[i].id),
                                groupId: id,
                                goal: list.goals[i],
                                canEdit: list.canEdit,
                                page: groupGoalsPath(id),
                              ),
                            ),
                          ),
                  ),
          ),
        ),
      ],
    );
  }
}
