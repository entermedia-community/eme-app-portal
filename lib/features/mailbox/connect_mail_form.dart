import 'package:eme_app_sdk/eme_app_sdk.dart' show currentUserProvider;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ph.dart';
import '../../providers/mailbox_provider.dart';
import '../../widgets/states.dart';

/// Asks for the user's own address and password, and for the mail servers when
/// the server does not know them.
class ConnectMailForm extends ConsumerStatefulWidget {
  const ConnectMailForm({super.key});

  @override
  ConsumerState<ConnectMailForm> createState() => _ConnectMailFormState();
}

class _ConnectMailFormState extends ConsumerState<ConnectMailForm> {
  late final _email = TextEditingController(
    text: ref.read(currentUserProvider)?.email ?? '',
  );
  final _password = TextEditingController();
  final _imap = TextEditingController();
  final _smtp = TextEditingController();
  final _username = TextEditingController();
  bool _imapStartTls = false;
  bool _smtpStartTls = false;
  bool _otherServer = false;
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

  Future<void> _connect() async {
    if (_busy) return;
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
      TextField(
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
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Connect your email', style: theme.textTheme.titleLarge),
                const SizedBox(height: 4),
                Text(
                  'Read and answer mail from your contacts here. Other mail is '
                  'not shown.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'Email address'),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _password,
                  obscureText: true,
                  autofillHints: const [AutofillHints.password],
                  onSubmitted: (_) => _connect(),
                  decoration: InputDecoration(
                    labelText: 'Mail password',
                    helperText:
                        'Gmail, Yahoo, iCloud, AOL and Fastmail need an app '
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
                      : (value) => setState(() => _otherServer = value!),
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
                  TextField(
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
                  icon: BusyIcon(Ph.plug, busy: _busy),
                  label: Text(_busy ? 'Connecting...' : 'Connect'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
