import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/emeserver_record.dart' show RecordRef;
import '../models/goal.dart';
import 'group_chat_provider.dart';
import 'portal_provider.dart';

/// The goals of one group that are open, or the ones that are completed.
typedef GoalListKey = ({String groupId, bool completed});

class GoalList {
  const GoalList({
    required this.goals,
    required this.canEdit,
    required this.total,
    required this.levels,
    required this.goalStatuses,
    required this.taskStatuses,
  });

  final List<Goal> goals;
  final bool canEdit;

  /// How many there are, also when they are not all loaded.
  final int total;

  final List<RecordRef> levels;
  final List<RecordRef> goalStatuses;
  final List<RecordRef> taskStatuses;

  bool get hasMore => goals.length < total;
}

final goalsProvider = AsyncNotifierProvider.autoDispose
    .family<GoalsNotifier, GoalList, GoalListKey>(GoalsNotifier.new);

class GoalsNotifier extends AsyncNotifier<GoalList> {
  GoalsNotifier(this.key);

  final GoalListKey key;
  int _pages = 1;

  @override
  Future<GoalList> build() async {
    final mediadb = ref.watch(mediadbServiceProvider);
    final goals = <String, Goal>{};
    var data = <String, dynamic>{};
    for (var page = 1; page <= _pages; page++) {
      data = await mediadb.collection(
        'goals',
        params: {
          'collectionid': key.groupId,
          'completed': '${key.completed}',
          'page': '$page',
        },
      );
      for (final row in data['results'] as List? ?? const []) {
        final goal = Goal.fromJson(row as Map);
        goals[goal.id] = goal;
      }
      if (page >= _number(data, 'pages')) break;
    }
    List<RecordRef> options(String name) => [
      for (final option in data[name] as List? ?? const [])
        RecordRef.fromJson(option),
    ];
    return GoalList(
      goals: goals.values.toList(),
      canEdit: data['canedit'] == true,
      total: _number(data, 'totalhits'),
      levels: options('levels'),
      goalStatuses: options('goalstatuses'),
      taskStatuses: options('taskstatuses'),
    );
  }

  static int _number(Map data, String name) {
    final response = data['response'];
    return int.tryParse('${response is Map ? response[name] : ''}') ?? 0;
  }

  void loadMore() {
    _pages++;
    ref.invalidateSelf();
  }
}

/// The roles a task can have (`collectiverole`).
final taskRolesProvider = FutureProvider.autoDispose<List<RecordRef>>((
  ref,
) async {
  final data = await ref.watch(mediadbServiceProvider).collection('teamroles');
  return [
    for (final role in data['roles'] as List? ?? const [])
      RecordRef.fromJson(role),
  ];
});

/// Every change to the goals of a group. The chat and the lists load again
/// after it.
final goalActionsProvider = Provider.family<GoalActions, String>(
  GoalActions.new,
);

class GoalActions {
  const GoalActions(this._ref, this._groupId);

  final Ref _ref;
  final String _groupId;

  Future<void> _change(
    String action,
    Map<String, String> params, [
    Map<String, String> fields = const {},
  ]) async {
    await _ref
        .read(mediadbServiceProvider)
        .collection(
          action,
          params: {'collectionid': _groupId, ...params},
          fields: fields,
        );
    _ref.invalidate(goalsProvider);
    final chat = groupChatProvider(_groupId);
    if (_ref.read(chat.exists)) await _ref.read(chat.notifier).refresh();
  }

  /// Makes a goal of a message: the first line is its name, every following
  /// line a task. As [priorities] it goes on the agenda.
  Future<void> fromMessage(String messageId, {required bool priorities}) =>
      _change('goalfrommessage', {
        'messageid': messageId,
        if (priorities) 'agenda': 'true',
      });

  /// Creates a goal without a [goalId].
  Future<void> save(String? goalId, Map<String, String> fields) =>
      _change('savegoal', {'goalid': ?goalId}, fields);

  Future<void> resolve(String goalId) =>
      _change('resolvegoal', {'goalid': goalId});

  Future<void> delete(String goalId) =>
      _change('deletegoal', {'goalid': goalId});

  /// Creates a task without a [taskId].
  Future<void> saveTask(
    String goalId,
    String? taskId,
    Map<String, String> fields,
  ) => _change('savetask', {'goalid': goalId, 'taskid': ?taskId}, fields);

  Future<void> deleteTask(String taskId) =>
      _change('deletetask', {'taskid': taskId});

  /// Without a [personId] the server picks the team member with this role.
  Future<void> addRole(
    String taskId,
    String roleId, {
    required String personId,
    required String note,
  }) => _change(
    'savetaskrole',
    {'taskid': taskId, 'collectiverole': roleId, 'add': 'true'},
    {'roleuserid': personId, 'name': note},
  );

  Future<void> saveRole(
    String taskId,
    TaskRole role, {
    required String personId,
    required String note,
  }) => _change('savetaskrole', _role(taskId, role), {
    'roleuserid': personId,
    'name': note,
  });

  Future<void> deleteRole(String taskId, TaskRole role) =>
      _change('deletetaskrole', _role(taskId, role));

  /// Counts one more action for the person with this role.
  Future<void> addAction(String taskId, TaskRole role) =>
      _change('addtaskaction', _role(taskId, role));

  Map<String, String> _role(String taskId, TaskRole role) => {
    'taskid': taskId,
    'collectiverole': role.role.id,
    'roleuserid': ?role.person?.id,
  };
}
