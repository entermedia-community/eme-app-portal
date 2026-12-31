import 'emeserver_record.dart';

/// A row of the emecontact table: a new-client lead assigned to an
/// AiProfessional record through the emeaiprofessional field.
class NewClientRecord {
  final String id;
  final String name;
  final RecordRef? owner;

  /// The AiProfessional this client is assigned to (emeaiprofessional).
  final RecordRef? aiProfessional;
  final String email;
  final String phoneNumber;
  final String clientStatus;

  /// Free-form lead note (stored in longcaption by the CSV import).
  final String note;
  final String sourcePath;

  /// The addresses in [email], which sometimes holds more than one. In lower
  /// case, as the mailbox knows them.
  List<String> get addresses => [
    for (final part in email.toLowerCase().split(RegExp(r'[,;\s]+')))
      if (part.contains('@')) part,
  ];

  const NewClientRecord({
    required this.id,
    required this.name,
    this.owner,
    this.aiProfessional,
    this.email = '',
    this.phoneNumber = '',
    this.clientStatus = '',
    this.note = '',
    this.sourcePath = '',
  });

  factory NewClientRecord.fromJson(Map<String, dynamic> json) {
    RecordRef? ref(dynamic value) {
      if (value == null) return null;
      final r = RecordRef.fromJson(value);
      return r.id.isEmpty ? null : r;
    }

    return NewClientRecord(
      id: '${json['id'] ?? ''}',
      name: localizedText(json['name']),
      owner: ref(json['owner']),
      // The server answers with a list, also for a single one.
      aiProfessional: refList(json['emeaiprofessional']).firstOrNull,
      email: localizedText(json['email']),
      phoneNumber: localizedText(json['phonenumber']),
      clientStatus: localizedText(json['clientstatus']),
      note: localizedText(json['longcaption']),
      sourcePath: localizedText(json['sourcepath']),
    );
  }
}
