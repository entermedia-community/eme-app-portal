import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/open_link.dart';
import '../../core/ph.dart';
import '../../core/save_file.dart';
import '../../models/mail_message.dart';
import '../../providers/mailbox_provider.dart';
import '../../widgets/list_detail_layout.dart';
import '../../widgets/record_form.dart' show unsavedChangesProvider;
import '../../widgets/states.dart';
import 'mailbox_nav.dart';

/// One opened email: its body, its files and the reply.
class MessageView extends ConsumerWidget {
  const MessageView({
    super.key,
    required this.contactId,
    required this.messageId,
  });

  final String contactId;
  final String messageId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = mailMessageProvider((
      contactId: contactId,
      messageId: messageId,
    ));
    final message = ref.watch(provider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DetailHeader(
          title: message.value?.summary.subject ?? 'Email',
          onClose: () => context.go(mailContactPath(contactId)),
        ),
        const Divider(),
        Expanded(
          child: message.when(
            loading: () => const LoadingState(),
            error: (e, _) => ErrorState(
              title: 'Could not load this email',
              error: e,
              onRetry: () => ref.invalidate(provider),
            ),
            data: (message) => SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Addresses(message: message),
                  const SizedBox(height: 20),
                  _Body(message: message),
                  if (message.attachments.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final (i, name) in message.attachments.indexed)
                          _Attachment(
                            messageId: messageId,
                            index: i,
                            name: name,
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 24),
                  _Reply(
                    contactId: contactId,
                    messageId: messageId,
                    to: message.replyTo,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Addresses extends StatelessWidget {
  const _Addresses({required this.message});

  final MailMessage message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SelectableText(
          message.summary.from,
          style: theme.textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        if (message.to.isNotEmpty)
          SelectableText('To: ${message.to}', style: muted),
        if (message.cc.isNotEmpty)
          SelectableText('Cc: ${message.cc}', style: muted),
        Text(formatDateTime(message.summary.date), style: muted),
      ],
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.message});

  final MailMessage message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (message.html.isEmpty) {
      return SelectableText(
        message.text.isEmpty ? 'This email has no text.' : message.text,
        style: theme.textTheme.bodyMedium,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (message.imagesRemoved)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              'Images in this email are not shown.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        SelectionArea(
          child: HtmlWidget(
            message.html,
            textStyle: theme.textTheme.bodyMedium,
            onTapUrl: (url) {
              final scheme = Uri.tryParse(url)?.scheme;
              if (scheme == 'http' || scheme == 'https' || scheme == 'mailto') {
                openInNewTab(url);
              }
              return true;
            },
          ),
        ),
      ],
    );
  }
}

class _Attachment extends ConsumerStatefulWidget {
  const _Attachment({
    required this.messageId,
    required this.index,
    required this.name,
  });

  final String messageId;
  final int index;
  final String name;

  @override
  ConsumerState<_Attachment> createState() => _AttachmentState();
}

class _AttachmentState extends ConsumerState<_Attachment> {
  bool _busy = false;

  Future<void> _download() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final bytes = await ref
          .read(inboxProvider.notifier)
          .attachment(widget.messageId, widget.index);
      saveFile(widget.name, bytes);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Could not download: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ActionChip(
    avatar: BusyIcon(Ph.paperclip, busy: _busy),
    label: Text(widget.name, overflow: TextOverflow.ellipsis),
    tooltip: 'Download ${widget.name}',
    onPressed: _busy ? null : _download,
  );
}

class _Reply extends ConsumerStatefulWidget {
  const _Reply({
    required this.contactId,
    required this.messageId,
    required this.to,
  });

  final String contactId;
  final String messageId;
  final String to;

  @override
  ConsumerState<_Reply> createState() => _ReplyState();
}

class _ReplyState extends ConsumerState<_Reply> {
  final _text = TextEditingController();
  bool _open = false;
  bool _sending = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _close() {
    _text.clear();
    ref.read(unsavedChangesProvider.notifier).set(false);
    setState(() => _open = false);
  }

  Future<void> _send() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _sending = true);
    try {
      final saved = await ref
          .read(inboxProvider.notifier)
          .reply(widget.contactId, widget.messageId, _text.text);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            saved
                ? 'Reply sent'
                : 'Reply sent, but it could not be saved in your sent mail',
          ),
        ),
      );
      if (mounted) _close();
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not send the reply: $e')),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_open) {
      return Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          onPressed: () => setState(() => _open = true),
          icon: const Icon(Ph.arrowBendUpLeft, size: 18),
          label: const Text('Reply'),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Reply to ${widget.to}',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _text,
          autofocus: true,
          enabled: !_sending,
          minLines: 5,
          maxLines: 14,
          decoration: const InputDecoration(hintText: 'Write your reply'),
          onChanged: (text) {
            ref
                .read(unsavedChangesProvider.notifier)
                .set(text.trim().isNotEmpty);
            setState(() {}); // the send button
          },
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: _sending || _text.text.trim().isEmpty ? null : _send,
              icon: BusyIcon(Ph.paperPlaneTilt, busy: _sending),
              label: Text(_sending ? 'Sending...' : 'Send'),
            ),
            TextButton(
              onPressed: _sending ? null : _close,
              child: const Text('Discard'),
            ),
          ],
        ),
      ],
    );
  }
}
