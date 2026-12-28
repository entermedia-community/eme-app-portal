import 'emeserver_record.dart';

/// A row of the entityactivityhistory table: one activity on an entity
/// (for clients, `moduleid` is emnewclient and `entityid` the client id).
class ActivityRecord {
  final String id;

  /// The entity this activity belongs to (a emnewclient id for clients).
  final String entityId;
  final RecordRef? module;

  /// What happened: entitiesaved, assetsadded, note, call, email, task ...
  final String operation;
  final DateTime? date;
  final RecordRef? user;

  /// Free-form note stored in historydetails.
  final String details;

  const ActivityRecord({
    required this.id,
    required this.entityId,
    this.module,
    this.operation = '',
    this.date,
    this.user,
    this.details = '',
  });

  /// A friendly label for the operation value.
  static String labelFor(String operation) {
    switch (operation) {
      case 'entitiesaved':
        return 'Updated';
      case 'assetsadded':
        return 'Assets added';
      case 'note':
        return 'Note';
      case 'call':
        return 'Call';
      case 'email':
        return 'Email';
      case 'task':
        return 'Task';
      default:
        return operation.isEmpty ? 'Activity' : operation;
    }
  }

  String get operationLabel => labelFor(operation);

  factory ActivityRecord.fromJson(Map<String, dynamic> json) {
    RecordRef? ref(dynamic value) {
      if (value == null) return null;
      final r = RecordRef.fromJson(value);
      return r.id.isEmpty ? null : r;
    }

    return ActivityRecord(
      id: '${json['id'] ?? ''}',
      entityId: localizedText(json['entityid']),
      module: ref(json['moduleid']),
      operation: localizedText(json['operation']),
      date: DateTime.tryParse(localizedText(json['date'])),
      user: ref(json['user']),
      details: localizedText(json['historydetails']),
    );
  }
}
