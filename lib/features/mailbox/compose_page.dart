import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ph.dart';
import '../../models/newclient_record.dart';
import '../../providers/customers_provider.dart';
import '../../providers/mailbox_provider.dart';
import '../../widgets/record_form.dart';

/// Writes a new email to a contact.
class ComposePage extends ConsumerStatefulWidget {
  const ComposePage({super.key});

  @override
  ConsumerState<ComposePage> createState() => _ComposePageState();
}

/// One address of a contact.
typedef _Recipient = ({String name, String address});

String _label(_Recipient r) =>
    r.name.isEmpty ? r.address : '${r.name} <${r.address}>';

class _ComposePageState extends ConsumerState<ComposePage> {
  final _to = TextEditingController();
  final _toFocus = FocusNode();
  final _subject = TextEditingController();
  final _text = TextEditingController();
  bool _savedToSent = true;

  @override
  void dispose() {
    _to.dispose();
    _toFocus.dispose();
    _subject.dispose();
    _text.dispose();
    super.dispose();
  }

  List<_Recipient> _recipients() => [
    for (final contact
        in ref.read(allClientsProvider).value?.values ??
            const <NewClientRecord>[])
      for (final address in contact.addresses)
        (name: contact.name, address: address),
  ]..sort((a, b) => _label(a).toLowerCase().compareTo(_label(b).toLowerCase()));

  /// A chosen contact, or a contact's address that was typed.
  _Recipient? _recipient() {
    final text = _to.text.trim().toLowerCase();
    return _recipients()
        .where((r) => r.address == text || _label(r).toLowerCase() == text)
        .firstOrNull;
  }

  Future<String> _send() async {
    final to = _recipient()!.address;
    _savedToSent = await ref
        .read(inboxProvider.notifier)
        .send(to: to, subject: _subject.text.trim(), text: _text.text);
    return to;
  }

  void _sent(String _) {
    final messenger = ScaffoldMessenger.of(
      Navigator.of(context, rootNavigator: true).context,
    );
    if (!_savedToSent) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('It could not be saved in your sent mail'),
        ),
      );
    }
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final contacts = ref.watch(allClientsProvider);
    return RecordFormPage(
      title: 'New email',
      saveLabel: 'Send',
      saveIcon: Ph.paperPlaneTilt,
      savingLabel: 'Sending...',
      savedMessage: 'Email sent',
      failedMessage: 'Could not send',
      onSave: _send,
      onSaved: _sent,
      sections: [
        FormSection('', [
          Autocomplete<_Recipient>(
            textEditingController: _to,
            focusNode: _toFocus,
            displayStringForOption: _label,
            optionsBuilder: (value) {
              final text = value.text.trim().toLowerCase();
              return _recipients().where(
                (r) => _label(r).toLowerCase().contains(text),
              );
            },
            fieldViewBuilder: (context, controller, focusNode, onSubmitted) =>
                TextFormField(
                  controller: controller,
                  focusNode: focusNode,
                  autocorrect: false,
                  keyboardType: TextInputType.emailAddress,
                  onFieldSubmitted: (_) => onSubmitted(),
                  decoration: InputDecoration(
                    labelText: 'To',
                    helperText: contacts.hasError
                        ? 'Your contacts could not be loaded'
                        : 'A contact with an email address',
                  ),
                  validator: (_) => _recipient() == null
                      ? 'Choose a contact with an email address'
                      : null,
                ),
          ),
          TextFormField(
            controller: _subject,
            maxLength: 500,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Subject',
              counterText: '',
            ),
          ),
          TextFormField(
            controller: _text,
            minLines: 8,
            maxLines: 16,
            decoration: const InputDecoration(
              labelText: 'Message',
              alignLabelWithHint: true,
            ),
            validator: (v) =>
                (v ?? '').trim().isEmpty ? 'Write a message first' : null,
          ),
        ]),
      ],
    );
  }
}
