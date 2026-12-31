import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/ph.dart';
import '../../models/goal.dart';
import '../../providers/goals_provider.dart';
import '../../theme/app_theme.dart' show StatusTone;
import '../../widgets/status_badge.dart';

StatusTone _goalTone(String? id) => switch (id) {
  'completed' || 'closed' => StatusTone.positive,
  'inprogress' => StatusTone.info,
  'critical' => StatusTone.danger,
  _ => StatusTone.neutral,
};

StatusTone _taskTone(String? id) => switch (id) {
  GoalTask.completed => StatusTone.positive,
  '2' || '4' => StatusTone.warning, // blocked, redo
  '7' || 'urgent' => StatusTone.danger,
  '1' || '6' => StatusTone.info, // pending, on agenda
  _ => StatusTone.neutral,
};

/// A goal with its tasks, in the chat and on the Goals page.
class GoalCard extends ConsumerStatefulWidget {
  const GoalCard({
    super.key,
    required this.groupId,
    required this.goal,
    required this.canEdit,
    required this.page,
  });

  final String groupId;
  final Goal goal;
  final bool canEdit;

  /// Address of the page the card is on, over which its forms open.
  final String page;

  @override
  ConsumerState<GoalCard> createState() => _GoalCardState();
}

class _GoalCardState extends ConsumerState<GoalCard> {
  /// One change at a time.
  bool _busy = false;

  GoalActions get _actions => ref.read(goalActionsProvider(widget.groupId));

  String get _path =>
      '${widget.page}/goal/${Uri.encodeComponent(widget.goal.id)}';

  Future<void> _run(Future<void> Function() change) async {
    if (_busy) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await change();
    } catch (e) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('Could not save: $e')));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _delete(
    String title,
    String message,
    Future<void> Function() delete, {
    String label = 'Delete',
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(label),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) await _run(delete);
  }

  @override
  Widget build(BuildContext context) {
    final goal = widget.goal;
    final canEdit = widget.canEdit;
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final due = goal.dueDay;
    final now = DateTime.now();
    final late =
        due != null &&
        !goal.isDone &&
        due.isBefore(DateTime(now.year, now.month, now.day));
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Icon(Ph.flag, size: 16, semanticLabel: 'Goal'),
                      if (goal.number.isNotEmpty)
                        Text('#${goal.number}', style: small),
                      if (goal.status case final status?)
                        StatusBadge(
                          label: status.name,
                          tone: _goalTone(status.id),
                        ),
                      if (goal.level case final level?)
                        Text(level.name, style: small),
                      if (due != null)
                        Text(
                          late
                              ? 'Overdue since ${formatDate(due)}'
                              : 'Due on ${formatDate(due)}',
                          style: late
                              ? small?.copyWith(color: theme.colorScheme.error)
                              : small,
                        ),
                    ],
                  ),
                ),
                if (canEdit)
                  _Menu(
                    tooltip: 'Goal actions',
                    enabled: !_busy,
                    items: [
                      ('Edit goal', () => context.go('$_path/edit')),
                      (
                        'Delete goal',
                        () => _delete(
                          'Delete this goal?',
                          goal.messageId.isEmpty
                              ? 'Its tasks are deleted too.'
                              : 'Its tasks are deleted too. The message stays '
                                    'in the chat.',
                          () => _actions.delete(goal.id),
                        ),
                      ),
                    ],
                  )
                else
                  const SizedBox(height: 40),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    goal.name.isEmpty ? 'Goal without a name' : goal.name,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (goal.details.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(goal.details),
                  ],
                  const SizedBox(height: 8),
                  if (goal.tasks.isEmpty)
                    Text('No tasks added yet.', style: small),
                ],
              ),
            ),
            for (final task in goal.tasks) ...[
              const Divider(height: 9),
              _task(task),
            ],
            const SizedBox(height: 8),
            if (_createdText(goal) case final text when text.isNotEmpty)
              Text(text, style: small),
            if (canEdit && !goal.isDone)
              Padding(
                padding: const EdgeInsets.only(top: 8, right: 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _busy ? null : () => context.go('$_path/task'),
                      icon: const Icon(Ph.plus, size: 18),
                      label: const Text('Add task'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _busy
                          ? null
                          : () => _run(() => _actions.resolve(goal.id)),
                      icon: const Icon(Ph.check, size: 18),
                      label: const Text('Resolve goal'),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  static String _createdText(Goal goal) {
    final created = goal.created;
    final owner = goal.owner;
    if (created == null && owner == null) return '';
    return [
      'Created',
      if (created != null) formatDate(created),
      if (owner != null) 'by ${owner.name}',
    ].join(' ');
  }

  Widget _task(GoalTask task) {
    final theme = Theme.of(context);
    final canEdit = widget.canEdit;
    final path = '$_path/task/${Uri.encodeComponent(task.id)}';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (canEdit && !task.isDone)
          IconButton(
            icon: const Icon(Ph.circle, size: 20),
            tooltip: 'Resolve task',
            visualDensity: VisualDensity.compact,
            onPressed: _busy
                ? null
                : () => _run(
                    () => _actions.saveTask(widget.goal.id, task.id, {
                      'taskstatus': GoalTask.completed,
                    }),
                  ),
          )
        else
          Padding(
            padding: const EdgeInsets.all(8),
            child: Icon(
              task.isDone ? Ph.checkCircle : Ph.circle,
              size: 20,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task.text,
                  style: task.isDone
                      ? TextStyle(
                          decoration: TextDecoration.lineThrough,
                          color: theme.colorScheme.onSurfaceVariant,
                        )
                      : null,
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (task.status case final status?)
                      StatusBadge(
                        label: status.name,
                        tone: _taskTone(status.id),
                      ),
                    if (task.assignee case final person?)
                      Text(person.name, style: theme.textTheme.bodySmall),
                    for (final role in task.roles) _role(task, role, path),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (canEdit)
          _Menu(
            tooltip: 'Task actions',
            enabled: !_busy,
            items: [
              ('Edit task', () => context.go(path)),
              ('Assign role', () => context.go('$path/role')),
              (
                'Delete task',
                () => _delete(
                  'Delete this task?',
                  task.text,
                  () => _actions.deleteTask(task.id),
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _role(GoalTask task, TaskRole role, String path) {
    final theme = Theme.of(context);
    final person = role.person;
    final label = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Text(
        [
          [role.role.name, ?person?.name].join(' · '),
          if (role.note.isNotEmpty) role.note,
        ].join('\n'),
        style: theme.textTheme.bodySmall,
      ),
    );
    final form = Uri(
      path: '$path/role',
      queryParameters: {'role': role.role.id, 'person': ?person?.id},
    );
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: widget.canEdit
                ? _Menu(
                    tooltip: 'Role actions',
                    enabled: !_busy,
                    items: [
                      ('Edit role', () => context.go('$form')),
                      (
                        'Remove role',
                        () => _delete(
                          'Remove this role?',
                          '${role.role.name} is taken off this task.',
                          () => _actions.deleteRole(task.id, role),
                          label: 'Remove',
                        ),
                      ),
                    ],
                    child: label,
                  )
                : label,
          ),
          if (person != null && widget.canEdit)
            Tooltip(
              message: 'Add an action for ${person.name}',
              child: InkWell(
                onTap: _busy
                    ? null
                    : () => _run(() => _actions.addAction(task.id, role)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      Text(
                        '${role.actions}',
                        style: theme.textTheme.labelMedium,
                      ),
                      const SizedBox(width: 4),
                      const Icon(Ph.plus, size: 14),
                    ],
                  ),
                ),
              ),
            )
          else if (person != null)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Text(
                '${role.actions}',
                style: theme.textTheme.labelMedium,
              ),
            ),
        ],
      ),
    );
  }
}

class _Menu extends StatelessWidget {
  const _Menu({
    required this.tooltip,
    required this.enabled,
    required this.items,
    this.child,
  });

  final String tooltip;
  final bool enabled;
  final List<(String label, VoidCallback onTap)> items;

  /// Opens the menu, instead of a button with dots.
  final Widget? child;

  @override
  Widget build(BuildContext context) => PopupMenuButton<VoidCallback>(
    tooltip: tooltip,
    enabled: enabled,
    icon: child == null ? const Icon(Ph.dotsThreeVertical, size: 20) : null,
    onSelected: (onTap) => onTap(),
    itemBuilder: (_) => [
      for (final (label, onTap) in items)
        PopupMenuItem(value: onTap, child: Text(label)),
    ],
    child: child,
  );
}
