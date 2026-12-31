import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/ph.dart';
import '../../models/mail_message.dart';
import '../../providers/customers_provider.dart';
import '../../providers/mailbox_provider.dart';
import '../../widgets/list_detail_layout.dart';
import '../../widgets/page_header.dart';
import '../../widgets/states.dart';
import 'compose_window.dart';
import 'connect_mail_form.dart';
import 'mailbox_nav.dart';
import 'message_view.dart';

/// `/mailbox`: the contacts with unread mail and the recent mail of all
/// contacts, or the form to connect a mail account.
class MailboxPage extends ConsumerWidget {
  const MailboxPage({super.key});

  Future<void> _disconnect(
    BuildContext context,
    WidgetRef ref,
    String email,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Disconnect $email?'),
        content: const Text(
          'Your mail stays on the mail server. To see it here again you need '
          'the password.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Disconnect'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(inboxProvider.notifier).disconnect();
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not disconnect: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inbox = ref.watch(inboxProvider);
    final email = inbox.value?.email ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Mailbox',
          onRefresh: () {
            ref.invalidate(inboxProvider);
            ref.invalidate(allClientsProvider);
          },
          actions: [
            if (inbox.value?.connected ?? false)
              if (MediaQuery.sizeOf(context).width < 480)
                IconButton.filled(
                  onPressed: () => openCompose(context, ref),
                  icon: const Icon(Ph.pencilSimple, size: 20),
                  tooltip: 'Compose',
                )
              else
                FilledButton.icon(
                  onPressed: () => openCompose(context, ref),
                  icon: const Icon(Ph.pencilSimple, size: 18),
                  label: const Text('Compose'),
                ),
            // Also after an error: a changed password needs a new connection.
            PopupMenuButton<void>(
              tooltip: 'Mail account',
              icon: const Icon(Ph.gear, size: 20),
              itemBuilder: (_) => [
                PopupMenuItem(
                  enabled: inbox.hasError || email.isNotEmpty,
                  onTap: () => context.go('/mailbox/account'),
                  child: const Text('Edit account'),
                ),
                PopupMenuItem(
                  enabled: inbox.hasError || email.isNotEmpty,
                  onTap: () => _disconnect(
                    context,
                    ref,
                    email.isEmpty ? 'your mail account' : email,
                  ),
                  child: Text(
                    email.isEmpty ? 'Disconnect account' : 'Disconnect $email',
                  ),
                ),
              ],
            ),
          ],
        ),
        Expanded(
          child: inbox.when(
            skipLoadingOnReload: true,
            loading: () => const LoadingState(),
            error: (e, _) => ErrorState(
              title: 'Could not load your mail',
              error: e,
              onRetry: () => ref.invalidate(inboxProvider),
            ),
            data: (inbox) => inbox.connected
                ? _Overview(inbox: inbox)
                : const ConnectMailForm(),
          ),
        ),
      ],
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview({required this.inbox});

  final Inbox inbox;

  @override
  Widget build(BuildContext context) {
    if (inbox.recent.isEmpty) {
      return const EmptyState(
        icon: Ph.envelopeOpen,
        title: 'No mail from contacts',
        message: 'Mail from addresses in Contacts shows up here.',
      );
    }
    Widget title(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(text, style: Theme.of(context).textTheme.titleSmall),
    );
    return ListView(
      children: [
        if (inbox.unreadContacts.isNotEmpty) ...[
          title('Unread'),
          for (final contact in inbox.unreadContacts)
            ListTile(
              leading: const Icon(Ph.user, size: 20),
              title: Text(contact.name),
              subtitle: Text(contact.email),
              trailing: Badge.count(count: contact.unread),
              onTap: () => context.go(mailContactPath(contact.id)),
            ),
        ],
        title('Recent mail'),
        for (final mail in inbox.recent)
          MailTile(
            mail: mail,
            title: mail.contact?.name ?? mail.from,
            onTap: () =>
                context.go(mailMessagePath(mail.contact?.id ?? '', mail.id)),
          ),
      ],
    );
  }
}

/// `/mailbox/<contact>` and `/mailbox/<contact>/<message>`: the mail with one
/// contact, beside the opened email or below it on small screens.
class ConversationPage extends ConsumerWidget {
  const ConversationPage({super.key, required this.contactId, this.messageId});

  final String contactId;
  final String? messageId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = messageId;
    final list = _ConversationList(contactId: contactId, selectedId: id);
    final message = id == null
        ? null
        : MessageView(key: ValueKey(id), contactId: contactId, messageId: id);
    if (isWideLayout(context)) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(width: 340, child: list),
          const VerticalDivider(),
          Expanded(
            child:
                message ??
                const EmptyState(icon: Ph.envelope, title: 'Select an email'),
          ),
        ],
      );
    }
    return IndexedStack(
      index: message == null ? 0 : 1,
      sizing: StackFit.expand,
      children: [list, message ?? const SizedBox.shrink()],
    );
  }
}

class _ConversationList extends ConsumerWidget {
  const _ConversationList({required this.contactId, required this.selectedId});

  final String contactId;
  final String? selectedId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final conversation = ref.watch(conversationProvider(contactId));
    void reload() => ref.invalidate(conversationProvider(contactId));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 8, 8),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Ph.arrowLeft, size: 20),
                tooltip: 'Back to the mailbox',
                onPressed: () => context.go('/mailbox'),
              ),
              Expanded(
                child: Text(
                  conversation.value?.contact.name ?? 'Mail',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              IconButton(
                icon: const Icon(Ph.arrowClockwise, size: 20),
                tooltip: 'Refresh',
                onPressed: reload,
              ),
              const SizedBox(width: 4),
              IconButton.filled(
                icon: const Icon(Ph.pencilSimple, size: 20),
                tooltip: 'Compose',
                onPressed: () => openCompose(context, ref, contactId),
              ),
            ],
          ),
        ),
        const Divider(),
        Expanded(
          child: conversation.when(
            skipLoadingOnReload: true,
            loading: () => const LoadingState(),
            error: (e, _) => ErrorState(
              title: 'Could not load this mail',
              error: e,
              onRetry: reload,
            ),
            data: (conversation) => conversation.messages.isEmpty
                ? const EmptyState(
                    icon: Ph.envelopeOpen,
                    title: 'No mail with this contact',
                  )
                : ListView.builder(
                    itemCount: conversation.messages.length,
                    itemBuilder: (context, i) {
                      final mail = conversation.messages[i];
                      return MailTile(
                        mail: mail,
                        title: mail.sent ? 'You' : conversation.contact.name,
                        selected: mail.id == selectedId,
                        onTap: () =>
                            context.go(mailMessagePath(contactId, mail.id)),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}

/// One email in a list: who, when and the subject. Unread ones are bold.
class MailTile extends StatelessWidget {
  const MailTile({
    super.key,
    required this.mail,
    required this.title,
    required this.onTap,
    this.selected = false,
  });

  final MailSummary mail;
  final String title;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final weight = mail.unread ? FontWeight.w700 : FontWeight.w400;
    final date = mail.date;
    final day = formatDay(date);
    return ListTile(
      selected: selected,
      selectedTileColor: theme.colorScheme.surfaceContainerHigh,
      leading: Icon(
        mail.sent
            ? Ph.paperPlaneTilt
            : mail.unread
            ? PhFill.envelope
            : Ph.envelopeOpen,
        size: 20,
        semanticLabel: mail.sent
            ? 'Sent'
            : mail.unread
            ? 'Unread'
            : 'Read',
      ),
      title: Row(
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontWeight: weight),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            date != null && day == 'Today' ? formatTime(date) : day,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
      subtitle: Row(
        children: [
          if (mail.answered) ...[
            const Icon(Ph.arrowBendUpLeft, size: 14, semanticLabel: 'Replied'),
            const SizedBox(width: 4),
          ],
          Expanded(
            child: Text(
              mail.subject,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontWeight: weight),
            ),
          ),
        ],
      ),
      onTap: onTap,
    );
  }
}
