import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/mail_message.dart';
import '../models/newclient_record.dart';
import 'customers_provider.dart';
import 'portal_provider.dart';

const _refreshEvery = Duration(minutes: 1);

/// No automatic retries: repeated logins with a wrong password can get the
/// user blocked by the mail server.
Duration? _noRetry(int _, Object _) => null;

List<MailSummary> _messages(Map<String, dynamic> json) => [
  for (final row in json['messages'] as List? ?? const [])
    MailSummary.fromJson(Map<String, dynamic>.from(row as Map)),
];

/// The user's connected mail account and the mail from contacts in it.
class Inbox {
  const Inbox({
    required this.connected,
    this.email = '',
    this.contacts = const [],
    this.recent = const [],
  });

  final bool connected;
  final String email;

  /// Who recent or unread mail is from, the newest mail first.
  final List<MailContact> contacts;
  final List<MailSummary> recent;

  Iterable<MailContact> get unreadContacts =>
      contacts.where((c) => c.unread > 0);

  int get unread => contacts.fold(0, (sum, c) => sum + c.unread);
}

/// The user's own choice of mail servers. The ports follow from the security.
typedef MailServers = ({
  String imap,
  bool imapStartTls,
  String smtp,
  bool smtpStartTls,
  String username,
});

/// The settings of the connected account. [servers] is null when the user did
/// not have to know them.
typedef MailAccount = ({String email, MailServers? servers});

/// Null when no account is connected. Does not sign in to the mail server, so
/// it also works when the password is no longer right.
final mailAccountProvider = FutureProvider.autoDispose<MailAccount?>((
  ref,
) async {
  final json = await ref.watch(mediadbServiceProvider).mailbox('account');
  if (json['connected'] != true) return null;
  final imap = '${json['imapserver'] ?? ''}';
  return (
    email: '${json['email'] ?? ''}',
    servers: imap.isEmpty
        ? null
        : (
            imap: imap,
            imapStartTls: json['imapsecurity'] == 'starttls',
            smtp: '${json['smtpserver'] ?? ''}',
            smtpStartTls: json['smtpsecurity'] == 'starttls',
            username: '${json['username'] ?? ''}',
          ),
  );
}, retry: _noRetry);

/// A file to send.
typedef MailAttachment = ({String name, Uint8List bytes});

class InboxNotifier extends AsyncNotifier<Inbox> {
  @override
  Future<Inbox> build() async {
    final service = ref.watch(mediadbServiceProvider);
    Timer? timer;
    // Mail can be loaded again while this load runs; then only the newer one
    // may start a timer.
    var replaced = false;
    ref.onDispose(() {
      replaced = true;
      timer?.cancel();
    });
    final json = await service.mailbox('inbox');
    final inbox = Inbox(
      connected: json['connected'] == true,
      email: '${json['email'] ?? ''}',
      contacts: [
        for (final row in json['contacts'] as List? ?? const [])
          MailContact.fromJson(Map<String, dynamic>.from(row as Map)),
      ],
      recent: _messages(json),
    );
    if (inbox.connected && !replaced) {
      timer = Timer(_refreshEvery, ref.invalidateSelf);
    }
    return inbox;
  }

  /// Connects an account, or changes the connected one; then an empty
  /// [password] keeps the saved one.
  /// Without [servers], the server knows where the mail of this address is.
  Future<void> connect(
    String email,
    String password, {
    MailServers? servers,
  }) async {
    await ref
        .read(mediadbServiceProvider)
        .mailbox(
          'connect',
          body: {
            'email': email,
            'password': password,
            if (servers != null) ...{
              'imapserver': servers.imap,
              'imapsecurity': servers.imapStartTls ? 'starttls' : 'ssl',
              'smtpserver': servers.smtp,
              'smtpsecurity': servers.smtpStartTls ? 'starttls' : 'ssl',
              if (servers.username.isNotEmpty) 'username': servers.username,
            },
          },
        );
    ref.invalidate(conversationProvider);
    ref.invalidateSelf();
  }

  Future<void> disconnect() async {
    await ref.read(mediadbServiceProvider).mailbox('disconnect', body: {});
    ref.invalidateSelf();
  }

  /// Sends a reply. False when it was sent but not saved in the sent folder.
  Future<bool> reply(String contactId, String messageId, String text) async {
    final json = await ref
        .read(mediadbServiceProvider)
        .mailbox('reply', body: {'id': messageId, 'text': text});
    ref.invalidate(conversationProvider(contactId));
    ref.invalidateSelf();
    return json['savedtosent'] != false;
  }

  /// Sends a new email; [to] and [cc] are addresses of contacts. False when it
  /// was sent but not saved in the sent folder.
  Future<bool> send({
    required String to,
    required String subject,
    required String text,
    List<String> cc = const [],
    List<MailAttachment> attachments = const [],
  }) async {
    final json = await ref
        .read(mediadbServiceProvider)
        .mailbox(
          'send',
          body: {
            'to': to,
            'subject': subject,
            'text': text,
            if (cc.isNotEmpty) 'cc': cc,
            if (attachments.isNotEmpty)
              'attachments': [
                for (final file in attachments)
                  {'name': file.name, 'content': base64Encode(file.bytes)},
              ],
          },
          // Giving up on a mail that is still being sent gets it sent twice.
          timeout: const Duration(minutes: 5),
        );
    ref.invalidate(conversationProvider);
    return json['savedtosent'] != false;
  }

  Future<Uint8List> attachment(String messageId, int index) async {
    final json = await ref
        .read(mediadbServiceProvider)
        .mailbox('attachment', query: {'id': messageId, 'index': '$index'});
    return base64Decode('${(json['attachment'] as Map)['content']}');
  }
}

final inboxProvider = AsyncNotifierProvider<InboxNotifier, Inbox>(
  InboxNotifier.new,
  retry: _noRetry,
);

/// Everyone the user can mail: contacts with recent mail first, then the other
/// contacts with an email address, by name. Empty without a mail account.
final mailContactsProvider = Provider<List<MailContact>>((ref) {
  final inbox = ref.watch(inboxProvider).value;
  if (inbox == null || !inbox.connected) return const [];
  final recent = {for (final c in inbox.contacts) c.id};
  final others = [
    for (final c
        in ref.watch(allClientsProvider).value?.values ??
            const <NewClientRecord>[])
      if (!recent.contains(c.id) && c.addresses.isNotEmpty)
        MailContact(
          id: c.id,
          name: c.name.isEmpty ? c.email : c.name,
          email: c.email,
        ),
  ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return [...inbox.contacts, ...others];
});

/// A contact and all mail from and to it, newest first.
typedef Conversation = ({MailContact contact, List<MailSummary> messages});

final conversationProvider = FutureProvider.autoDispose
    .family<Conversation, String>((ref, contactId) async {
      final json = await ref
          .watch(mediadbServiceProvider)
          .mailbox('conversation', query: {'contactid': contactId});
      return (
        contact: MailContact.fromJson(
          Map<String, dynamic>.from(json['contact'] as Map),
        ),
        messages: _messages(json),
      );
    }, retry: _noRetry);

/// One email with its body. Opening it marks it as read on the mail server,
/// so the unread counts are loaded again.
final mailMessageProvider = FutureProvider.autoDispose
    .family<MailMessage, ({String contactId, String messageId})>((
      ref,
      key,
    ) async {
      final json = await ref
          .watch(mediadbServiceProvider)
          .mailbox('message', query: {'id': key.messageId});
      if (ref.mounted) {
        final listed = ref.read(conversationProvider(key.contactId)).value;
        final wasRead =
            listed?.messages.any((m) => m.id == key.messageId && !m.unread) ??
            false;
        if (!wasRead) {
          ref.invalidate(inboxProvider);
          ref.invalidate(conversationProvider(key.contactId));
        }
      }
      return MailMessage.fromJson(
        Map<String, dynamic>.from(json['message'] as Map),
      );
    }, retry: _noRetry);
