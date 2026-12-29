/// A contact in the mailbox, with how many of its emails are unread.
class MailContact {
  const MailContact({
    required this.id,
    required this.name,
    this.email = '',
    this.unread = 0,
  });

  final String id;
  final String name;
  final String email;
  final int unread;

  factory MailContact.fromJson(Map<String, dynamic> json) => MailContact(
    id: '${json['id'] ?? ''}',
    name: '${json['name'] ?? json['email'] ?? ''}',
    email: '${json['email'] ?? ''}',
    unread: json['unread'] is int ? json['unread'] as int : 0,
  );
}

/// One email as it is listed.
class MailSummary {
  const MailSummary({
    required this.id,
    required this.subject,
    required this.from,
    required this.date,
    required this.sent,
    required this.unread,
    required this.answered,
    this.contact,
  });

  final String id;
  final String subject;
  final String from;
  final DateTime? date;

  /// Sent by the user, not received.
  final bool sent;
  final bool unread;
  final bool answered;

  /// Who it is from; only in the list of recent mail.
  final MailContact? contact;

  factory MailSummary.fromJson(Map<String, dynamic> json) {
    final subject = '${json['subject'] ?? ''}'.trim();
    final contact = json['contact'];
    return MailSummary(
      id: '${json['id'] ?? ''}',
      subject: subject.isEmpty ? '(no subject)' : subject,
      from: '${json['from'] ?? ''}',
      date: DateTime.tryParse('${json['date'] ?? ''}'),
      sent: json['sent'] == true,
      unread: json['unread'] == true,
      answered: json['answered'] == true,
      contact: contact is Map
          ? MailContact.fromJson(Map<String, dynamic>.from(contact))
          : null,
    );
  }
}

/// An opened email.
class MailMessage {
  const MailMessage({
    required this.summary,
    required this.to,
    required this.cc,
    required this.replyTo,
    required this.text,
    required this.html,
    required this.imagesRemoved,
    required this.attachments,
  });

  final MailSummary summary;
  final String to;
  final String cc;

  /// Who a reply goes to; the server decides this.
  final String replyTo;
  final String text;

  /// Cleaned by the server: formatting and links only. Empty for plain text.
  final String html;
  final bool imagesRemoved;

  /// File names. The position is what the server knows the file by.
  final List<String> attachments;

  factory MailMessage.fromJson(Map<String, dynamic> json) => MailMessage(
    summary: MailSummary.fromJson(json),
    to: '${json['to'] ?? ''}',
    cc: '${json['cc'] ?? ''}',
    replyTo: '${json['replyto'] ?? ''}',
    text: '${json['text'] ?? ''}',
    html: '${json['html'] ?? ''}',
    imagesRemoved: json['imagesremoved'] == true,
    attachments: [
      for (final file in json['attachments'] as List? ?? const [])
        '${(file as Map)['name']}',
    ],
  );
}
