import 'package:eme_app_sdk/eme_app_sdk.dart' show currentUserProvider;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ph.dart';
import '../../providers/mailbox_provider.dart';
import '../../widgets/form_dialog.dart';
import '../../widgets/record_form.dart' show unsavedChangesProvider;
import '../../widgets/states.dart';

/// Changes the settings of the connected mail account.
class EditMailAccountPage extends ConsumerWidget {
  const EditMailAccountPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const title = 'Edit mail account';
    Widget page(Widget body) => FormFrame.message(title: title, message: body);
    return ref
        .watch(mailAccountProvider)
        .when(
          loading: () => page(const LoadingState()),
          error: (e, _) => page(
            ErrorState(
              title: 'Could not load the mail account',
              error: e,
              onRetry: () => ref.invalidate(mailAccountProvider),
            ),
          ),
          data: (account) => account == null
              ? page(
                  const EmptyState(
                    icon: Ph.plug,
                    title: 'No mail account is connected',
                  ),
                )
              : FormFrame(
                  title: title,
                  body: ConnectMailForm(account: account),
                ),
        );
  }
}

/// Asks for the user's own address and password, and for the mail servers when
/// the server does not know them. With an [account], it changes that one.
class ConnectMailForm extends ConsumerStatefulWidget {
  const ConnectMailForm({super.key, this.account});

  final MailAccount? account;

  @override
  ConsumerState<ConnectMailForm> createState() => _ConnectMailFormState();
}

class _ConnectMailFormState extends ConsumerState<ConnectMailForm> {
  late final bool _editing = widget.account != null;
  late final MailServers? _servers = widget.account?.servers;
  late final _email = TextEditingController(
    text: widget.account?.email ?? ref.read(currentUserProvider)?.email ?? '',
  );
  final _password = TextEditingController();
  late final _imap = TextEditingController(text: _servers?.imap);
  late final _smtp = TextEditingController(text: _servers?.smtp);
  late final _username = TextEditingController(text: _servers?.username);
  late bool _imapStartTls = _servers?.imapStartTls ?? false;
  late bool _smtpStartTls = _servers?.smtpStartTls ?? false;
  late bool _otherServer = _servers != null;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _imap.dispose();
    _smtp.dispose();
    _username.dispose();
    super.dispose();
  }

  void _changed() {
    if (_editing) ref.read(unsavedChangesProvider.notifier).set(true);
  }

  Future<void> _connect() async {
    if (_busy) return;
    // Of the page behind the dialog, which stays.
    final pageMessenger = ScaffoldMessenger.of(
      Navigator.of(context, rootNavigator: true).context,
    );
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(inboxProvider.notifier)
          .connect(
            _email.text.trim(),
            _password.text,
            servers: _otherServer
                ? (
                    imap: _imap.text.trim(),
                    imapStartTls: _imapStartTls,
                    smtp: _smtp.text.trim(),
                    smtpStartTls: _smtpStartTls,
                    username: _username.text.trim(),
                  )
                : null,
          );
      if (!_editing || !mounted) return;
      ref.read(unsavedChangesProvider.notifier).set(false);
      pageMessenger.showSnackBar(
        const SnackBar(content: Text('Mail account saved')),
      );
      context.pop();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _server({
    required String label,
    required String hint,
    required TextEditingController controller,
    required ({int tls, int startTls}) ports,
    required bool startTls,
    required ValueChanged<bool> onStartTls,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextFormField(
        controller: controller,
        keyboardType: TextInputType.url,
        autocorrect: false,
        textInputAction: TextInputAction.next,
        decoration: InputDecoration(labelText: label, hintText: hint),
      ),
      const SizedBox(height: 8),
      DropdownButtonFormField<bool>(
        initialValue: startTls,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Security'),
        items: [
          DropdownMenuItem(
            value: false,
            child: Text('SSL/TLS (port ${ports.tls})'),
          ),
          DropdownMenuItem(
            value: true,
            child: Text('STARTTLS (port ${ports.startTls})'),
          ),
        ],
        onChanged: (value) => onStartTls(value!),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      heightFactor: _editing ? 1 : null, // a dialog is as high as its content
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Form(
            onChanged: _changed,
            child: AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!_editing) ...[
                    Text(
                      'Connect your email',
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Read and answer mail from your contacts here. Other mail '
                      'is not shown.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Email address',
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _password,
                    obscureText: true,
                    autofillHints: const [AutofillHints.password],
                    onFieldSubmitted: (_) => _connect(),
                    decoration: InputDecoration(
                      labelText: 'Mail password',
                      helperText: _editing
                          ? 'Leave empty to keep the saved password. It is '
                                'needed to change the address or a mail server.'
                          : 'Gmail, Yahoo, iCloud, AOL and Fastmail need an app '
                                'password, made in the settings of that account.',
                      helperMaxLines: 3,
                      errorText: _error,
                      errorMaxLines: 5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    value: _otherServer,
                    onChanged: _busy
                        ? null
                        : (value) {
                            setState(() => _otherServer = value!);
                            _changed();
                          },
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: const Text('Enter the mail servers myself'),
                  ),
                  if (_otherServer) ...[
                    const SizedBox(height: 8),
                    _server(
                      label: 'Incoming server (IMAP)',
                      hint: 'imap.example.com',
                      controller: _imap,
                      ports: (tls: 993, startTls: 143),
                      startTls: _imapStartTls,
                      onStartTls: (v) => setState(() => _imapStartTls = v),
                    ),
                    const SizedBox(height: 16),
                    _server(
                      label: 'Outgoing server (SMTP)',
                      hint: 'smtp.example.com',
                      controller: _smtp,
                      ports: (tls: 465, startTls: 587),
                      startTls: _smtpStartTls,
                      onStartTls: (v) => setState(() => _smtpStartTls = v),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _username,
                      autocorrect: false,
                      decoration: const InputDecoration(
                        labelText: 'User name',
                        helperText: 'Only if it is not your email address',
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: _busy ? null : _connect,
                    icon: BusyIcon(
                      _editing ? Ph.floppyDisk : Ph.plug,
                      busy: _busy,
                    ),
                    label: Text(
                      _busy
                          ? 'Connecting...'
                          : _editing
                          ? 'Save changes'
                          : 'Connect',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
