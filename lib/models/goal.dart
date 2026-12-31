import 'dart:convert';

import 'emeserver_record.dart' show RecordRef, localizedText, refOrNull;

/// A text field. The website stores what comes from its chat as a Quill delta
/// or HTML.
String _text(Object? value) {
  final text = localizedText(value).trim();
  if (text.startsWith('{') || text.startsWith('[')) {
    try {
      final json = jsonDecode(text);
      final ops = json is Map ? json['ops'] : json;
      if (ops is List && ops.every((op) => op is Map && op['insert'] != null)) {
        return [
          for (final op in ops)
            if ((op as Map)['insert'] case final String insert) insert,
        ].join().trim();
      }
    } on FormatException {
      return text; // it only looks like JSON
    }
  }
  if (!RegExp(r'</(p|div|li|span|b|strong|a)>|<br').hasMatch(text)) return text;
  return text
      .replaceAll(RegExp(r'<br\s*/?>|</(p|div|li)>'), '\n')
      .replaceAll(RegExp(r'</?[a-zA-Z][^>]*>'), '')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&amp;', '&')
      .trim();
}

/// A list value, which has no name when it is not in the server's list.
RecordRef? _ref(Object? value) {
  final ref = refOrNull(value);
  if (ref == null) return null;
  if (ref.name.isNotEmpty && ref.name != ref.id) return ref;
  return RecordRef(
    id: ref.id,
    name: '${ref.id[0].toUpperCase()}${ref.id.substring(1)}',
  );
}

/// A person keeps the id as the name when the server has none.
RecordRef? _person(Object? value) {
  final ref = refOrNull(value);
  if (ref == null) return null;
  return ref.name.isEmpty ? RecordRef(id: ref.id, name: ref.id) : ref;
}

/// One `projectgoal` of a group with its tasks, as `goal.json` has it.
class Goal {
  const Goal({
    required this.id,
    required this.name,
    this.details = '',
    this.number = '',
    this.messageId = '',
    this.status,
    this.level,
    this.owner,
    this.dueDay,
    this.created,
    this.tasks = const [],
  });

  factory Goal.fromJson(Map json) => Goal(
    id: '${json['id'] ?? ''}',
    name: _text(json['name']),
    details: _text(json['details']),
    number: _text(json['ticketnumber']),
    messageId: refOrNull(json['chatparentid'])?.id ?? '',
    status: _ref(json['projectstatus']),
    level: _ref(json['ticketlevel']),
    owner: _person(json['owner']),
    dueDay: DateTime.tryParse('${json['dueday'] ?? ''}'),
    created: DateTime.tryParse('${json['creationdate'] ?? ''}'),
    tasks: [
      for (final task in json['tasks'] as List? ?? const [])
        GoalTask.fromJson(task as Map),
    ],
  );

  final String id;
  final String name;
  final String details;

  /// The ticket number.
  final String number;

  /// The chat message it was made from; empty without one.
  final String messageId;
  final RecordRef? status;
  final RecordRef? level;
  final RecordRef? owner;
  final DateTime? dueDay;
  final DateTime? created;
  final List<GoalTask> tasks;

  bool get isDone => const {'completed', 'closed'}.contains(status?.id);
}

/// One `goaltask`.
class GoalTask {
  const GoalTask({
    required this.id,
    required this.text,
    this.status,
    this.assignee,
    this.roles = const [],
  });

  factory GoalTask.fromJson(Map json) => GoalTask(
    id: '${json['id'] ?? ''}',
    text: _text(json['comment']),
    status: _ref(json['taskstatus']),
    assignee: _person(json['completedby']),
    roles: [
      for (final role in json['roles'] as List? ?? const [])
        TaskRole.fromJson(role as Map),
    ],
  );

  /// Id of the completed taskstatus.
  static const completed = '3';

  final String id;
  final String text;
  final RecordRef? status;
  final RecordRef? assignee;
  final List<TaskRole> roles;

  bool get isDone => status?.id == completed;
}

/// Who does what for a task, and how often it was done.
class TaskRole {
  const TaskRole({
    required this.role,
    this.person,
    this.note = '',
    this.actions = 0,
  });

  factory TaskRole.fromJson(Map json) => TaskRole(
    role: _ref(json['collectiverole']) ?? const RecordRef(id: '', name: ''),
    person: _person(json['roleuserid']),
    note: _text(json['note']),
    actions: int.tryParse('${json['actioncount'] ?? ''}') ?? 0,
  );

  final RecordRef role;
  final RecordRef? person;
  final String note;
  final int actions;
}
