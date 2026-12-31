import 'package:eme_app_sdk/eme_app_sdk.dart' show currentUserProvider;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/ph.dart';
import '../../models/emeserver_record.dart' show RecordRef;
import '../../models/goal.dart';
import '../../providers/goals_provider.dart';
import '../../providers/group_chat_provider.dart';
import '../../providers/groups_provider.dart';
import '../../widgets/form_dialog.dart';
import '../../widgets/record_form.dart';
import '../../widgets/ref_picker.dart';
import '../../widgets/states.dart';

/// Loads what a goal form needs, then shows it.
class _GoalLoader extends ConsumerWidget {
  const _GoalLoader({
    required this.title,
    required this.groupId,
    required this.goalId,
    required this.builder,
  });

  final String title;
  final String groupId;

  /// Null for a new goal.
  final String? goalId;

  /// Null when what the form is about is no longer there.
  final Widget? Function(GoalList options, Goal? goal) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(goalsProvider((groupId: groupId, completed: false)));
    Widget page(Widget body) => FormFrame.message(title: title, message: body);
    final options = open.value;
    if (options == null) {
      return page(
        open.hasError
            ? ErrorState(
                title: 'Could not load the goals',
                error: open.error!,
                onRetry: () => ref.invalidate(goalsProvider),
              )
            : const LoadingState(),
      );
    }
    if (!options.canEdit) {
      return page(
        const EmptyState(
          icon: Ph.flag,
          title: 'Only the team can change goals',
        ),
      );
    }
    Goal? goal;
    if (goalId != null) {
      final chat = ref.watch(groupChatProvider(groupId));
      bool isGoal(Goal g) => g.id == goalId;
      goal =
          options.goals.where(isGoal).firstOrNull ??
          chat.value?.goals.values.where(isGoal).firstOrNull;
      if (goal == null) {
        final done = ref.watch(
          goalsProvider((groupId: groupId, completed: true)),
        );
        goal = done.value?.goals.where(isGoal).firstOrNull;
        if (goal == null && (chat.isLoading || done.isLoading)) {
          return page(const LoadingState());
        }
        if (goal == null && done.hasError) {
          return page(
            ErrorState(
              title: 'Could not load the goal',
              error: done.error!,
              onRetry: () => ref.invalidate(goalsProvider),
            ),
          );
        }
      }
    }
    final form = goalId != null && goal == null ? null : builder(options, goal);
    return form ??
        page(
          const EmptyState(
            icon: Ph.flag,
            title: 'This is no longer here',
            message: 'Someone may have deleted it.',
          ),
        );
  }
}

/// The team of the group, to choose a person from.
List<RecordRef> _team(WidgetRef ref, String groupId) {
  final groups = ref.watch(groupsProvider).value ?? const [];
  final group = groups.where((g) => g.id == groupId).firstOrNull;
  return [
    for (final member in group?.team ?? const [])
      RecordRef(id: member.userId, name: member.displayName),
  ];
}

RecordRef? _option(List<RecordRef> options, String id) =>
    options.where((o) => o.id == id).firstOrNull;

/// Creates a goal, or edits the one with [goalId].
class GoalFormPage extends StatelessWidget {
  const GoalFormPage({super.key, required this.groupId, this.goalId});

  final String groupId;
  final String? goalId;

  @override
  Widget build(BuildContext context) => _GoalLoader(
    title: goalId == null ? 'New goal' : 'Edit goal',
    groupId: groupId,
    goalId: goalId,
    builder: (options, goal) =>
        _GoalForm(groupId: groupId, options: options, goal: goal),
  );
}

class _GoalForm extends ConsumerStatefulWidget {
  const _GoalForm({
    required this.groupId,
    required this.options,
    required this.goal,
  });

  final String groupId;
  final GoalList options;
  final Goal? goal;

  @override
  ConsumerState<_GoalForm> createState() => _GoalFormState();
}

class _GoalFormState extends ConsumerState<_GoalForm> {
  late final _name = TextEditingController(text: widget.goal?.name);
  late final _details = TextEditingController(text: widget.goal?.details);
  late RecordRef? _level =
      widget.goal?.level ?? _option(widget.options.levels, '1');
  late RecordRef? _status =
      widget.goal?.status ?? _option(widget.options.goalStatuses, 'open');
  late DateTime? _due = widget.goal?.dueDay;

  @override
  void dispose() {
    _name.dispose();
    _details.dispose();
    super.dispose();
  }

  Future<String> _save() async {
    final id = widget.goal?.id;
    final due = _due;
    await ref.read(goalActionsProvider(widget.groupId)).save(id, {
      'name': _name.text.trim(),
      'details': _details.text.trim(),
      'ticketlevel': ?_level?.id,
      'projectstatus': ?_status?.id,
      'deliverydate': due == null
          ? ''
          : due.toIso8601String().substring(0, 'yyyy-mm-dd'.length),
    });
    return id ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.goal == null;
    return RecordFormPage(
      title: isNew ? 'New goal' : 'Edit goal',
      saveLabel: isNew ? 'Create goal' : 'Save changes',
      savedMessage: isNew ? 'Goal created' : 'Goal saved',
      onSave: _save,
      sections: [
        FormSection('', [
          TextFormField(
            controller: _name,
            autofocus: isNew,
            decoration: const InputDecoration(
              labelText: 'Name',
              helperText: 'Required',
            ),
            validator: (v) =>
                (v ?? '').trim().isEmpty ? 'Name is required' : null,
          ),
          TextFormField(
            controller: _details,
            decoration: const InputDecoration(
              labelText: 'Details',
              alignLabelWithHint: true,
            ),
            minLines: 3,
            maxLines: 8,
          ),
          RefPicker(
            label: 'Level',
            noneLabel: null,
            options: widget.options.levels,
            selected: _level,
            onChanged: (value) => _level = value,
          ),
          RefPicker(
            label: 'Status',
            noneLabel: null,
            options: widget.options.goalStatuses,
            selected: _status,
            onChanged: (value) => _status = value,
          ),
          _DayField(
            label: 'Due date',
            initialValue: _due,
            onChanged: (value) => _due = value,
          ),
        ]),
      ],
    );
  }
}

/// Creates a task, or edits the one with [taskId].
class TaskFormPage extends StatelessWidget {
  const TaskFormPage({
    super.key,
    required this.groupId,
    required this.goalId,
    this.taskId,
  });

  final String groupId;
  final String goalId;
  final String? taskId;

  @override
  Widget build(BuildContext context) => _GoalLoader(
    title: taskId == null ? 'Add task' : 'Edit task',
    groupId: groupId,
    goalId: goalId,
    builder: (options, goal) {
      final task = goal!.tasks.where((t) => t.id == taskId).firstOrNull;
      if (taskId != null && task == null) return null;
      return _TaskForm(
        groupId: groupId,
        options: options,
        goal: goal,
        task: task,
      );
    },
  );
}

class _TaskForm extends ConsumerStatefulWidget {
  const _TaskForm({
    required this.groupId,
    required this.options,
    required this.goal,
    required this.task,
  });

  final String groupId;
  final GoalList options;
  final Goal goal;
  final GoalTask? task;

  @override
  ConsumerState<_TaskForm> createState() => _TaskFormState();
}

class _TaskFormState extends ConsumerState<_TaskForm> {
  late final _text = TextEditingController(text: widget.task?.text);
  late RecordRef? _status =
      widget.task?.status ?? _option(widget.options.taskStatuses, '0');
  late RecordRef? _person = widget.task == null
      ? _option(
          _team(ref, widget.groupId),
          ref.read(currentUserProvider)?.username ?? '',
        )
      : widget.task!.assignee;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<String> _save() async {
    final id = widget.task?.id;
    await ref.read(goalActionsProvider(widget.groupId)).saveTask(
      widget.goal.id,
      id,
      {
        'comment': _text.text.trim(),
        'taskstatus': ?_status?.id,
        'completedby': _person?.id ?? '',
      },
    );
    return id ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.task == null;
    return RecordFormPage(
      title: isNew ? 'Add task' : 'Edit task',
      saveLabel: isNew ? 'Add task' : 'Save changes',
      savedMessage: isNew ? 'Task added' : 'Task saved',
      onSave: _save,
      sections: [
        FormSection('', [
          TextFormField(
            controller: _text,
            autofocus: isNew,
            decoration: const InputDecoration(
              labelText: 'Task',
              helperText: 'Required',
              alignLabelWithHint: true,
            ),
            minLines: 3,
            maxLines: 8,
            validator: (v) =>
                (v ?? '').trim().isEmpty ? 'Task is required' : null,
          ),
          RefPicker(
            label: 'Assigned to',
            noneLabel: 'Nobody',
            options: _team(ref, widget.groupId),
            selected: _person,
            onChanged: (value) => _person = value,
          ),
          RefPicker(
            label: 'Status',
            noneLabel: null,
            options: widget.options.taskStatuses,
            selected: _status,
            onChanged: (value) => _status = value,
          ),
        ]),
      ],
    );
  }
}

/// Gives a task a role, or edits the role [roleId] of [personId].
class TaskRoleFormPage extends ConsumerWidget {
  const TaskRoleFormPage({
    super.key,
    required this.groupId,
    required this.goalId,
    required this.taskId,
    this.roleId,
    this.personId,
  });

  final String groupId;
  final String goalId;
  final String taskId;
  final String? roleId;
  final String? personId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final title = roleId == null ? 'Assign role' : 'Edit role';
    final roles = ref.watch(taskRolesProvider);
    if (roles.value == null) {
      return FormFrame.message(
        title: title,
        message: roles.hasError
            ? ErrorState(
                title: 'Could not load the roles',
                error: roles.error!,
                onRetry: () => ref.invalidate(taskRolesProvider),
              )
            : const LoadingState(),
      );
    }
    return _GoalLoader(
      title: title,
      groupId: groupId,
      goalId: goalId,
      builder: (_, goal) {
        final task = goal!.tasks.where((t) => t.id == taskId).firstOrNull;
        final role = task?.roles
            .where((r) => r.role.id == roleId && r.person?.id == personId)
            .firstOrNull;
        if (task == null || (roleId != null && role == null)) return null;
        return _RoleForm(
          groupId: groupId,
          taskId: taskId,
          roles: roles.requireValue,
          role: role,
        );
      },
    );
  }
}

class _RoleForm extends ConsumerStatefulWidget {
  const _RoleForm({
    required this.groupId,
    required this.taskId,
    required this.roles,
    required this.role,
  });

  final String groupId;
  final String taskId;
  final List<RecordRef> roles;
  final TaskRole? role;

  @override
  ConsumerState<_RoleForm> createState() => _RoleFormState();
}

class _RoleFormState extends ConsumerState<_RoleForm> {
  late final _note = TextEditingController(text: widget.role?.note);
  RecordRef? _role;
  late RecordRef? _person = widget.role?.person;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<String> _save() async {
    final actions = ref.read(goalActionsProvider(widget.groupId));
    final person = _person?.id ?? '';
    final note = _note.text.trim();
    if (widget.role case final role?) {
      await actions.saveRole(widget.taskId, role, personId: person, note: note);
    } else {
      await actions.addRole(
        widget.taskId,
        _role!.id,
        personId: person,
        note: note,
      );
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final role = widget.role;
    return RecordFormPage(
      title: role == null ? 'Assign role' : 'Edit role',
      saveLabel: role == null ? 'Assign role' : 'Save changes',
      savedMessage: role == null ? 'Role assigned' : 'Role saved',
      onSave: _save,
      sections: [
        FormSection(role?.role.name ?? '', [
          if (role == null)
            RefPicker(
              label: 'Role',
              noneLabel: null,
              options: widget.roles,
              selected: _role,
              onChanged: (value) => _role = value,
              validator: (value) => value == null ? 'Choose a role' : null,
            ),
          RefPicker(
            label: 'Person',
            noneLabel: role == null
                ? 'The team member with this role'
                : 'Nobody',
            options: _team(ref, widget.groupId),
            selected: _person,
            onChanged: (value) => _person = value,
          ),
          TextFormField(
            controller: _note,
            decoration: const InputDecoration(
              labelText: 'Note',
              alignLabelWithHint: true,
            ),
            minLines: 2,
            maxLines: 6,
          ),
        ]),
      ],
    );
  }
}

/// A day without a time, or none.
class _DayField extends StatelessWidget {
  const _DayField({
    required this.label,
    required this.initialValue,
    required this.onChanged,
  });

  final String label;
  final DateTime? initialValue;
  final ValueChanged<DateTime?> onChanged;

  @override
  Widget build(BuildContext context) => FormField<DateTime>(
    initialValue: initialValue,
    builder: (field) {
      final day = field.value;
      void set(DateTime? value) {
        onChanged(value);
        field.didChange(value);
      }

      Future<void> pick() async {
        final now = DateTime.now();
        final picked = await showDatePicker(
          context: context,
          initialDate: day ?? now,
          firstDate: DateTime(2000),
          lastDate: DateTime(now.year + 20, 12, 31),
        );
        if (picked != null && field.mounted) set(picked);
      }

      return InkWell(
        onTap: pick,
        borderRadius: BorderRadius.circular(8),
        child: InputDecorator(
          isEmpty: day == null,
          decoration: InputDecoration(
            labelText: label,
            suffixIcon: day == null
                ? const Icon(Ph.calendarBlank, size: 20)
                : IconButton(
                    onPressed: () => set(null),
                    icon: const Icon(Ph.x, size: 18),
                    tooltip: 'Clear the date',
                  ),
          ),
          child: day == null ? null : Text(formatDate(day)),
        ),
      );
    },
  );
}
