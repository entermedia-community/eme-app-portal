import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/ph.dart';
import '../../core/pick_files.dart';
import '../../core/picked_file.dart';
import '../../models/newclient_record.dart';
import '../../providers/customers_provider.dart';
import '../../providers/mailbox_provider.dart';
import '../../widgets/form_dialog.dart';
import '../../widgets/record_form.dart';
import '../../widgets/states.dart';

/// Opens the file dialog.
final filePickerProvider = Provider<Future<List<PickedFile>> Function()>(
  (_) => pickFiles,
);

/// All attachments together; the server has the same limit.
const _maxAttachments = 15 * 1024 * 1024;

/// Writes a new email to a contact; to the one with [contactId] unless the
/// user chooses another.
class ComposePage extends ConsumerWidget {
  const ComposePage({super.key, this.contactId});

  final String? contactId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = contactId;
    if (id == null) return const _ComposeForm();
    final contacts = ref.watch(allClientsProvider);
    // Opened by its address, the contacts are not there yet.
    if (contacts.isLoading && !contacts.hasValue) {
      return FormFrame.message(
        title: 'New email',
        message: const LoadingState(),
      );
    }
    final contact = contacts.value?[id];
    final address = contact?.addresses.firstOrNull;
    return _ComposeForm(
      to: address == null ? null : (name: contact!.name, address: address),
    );
  }
}

class _ComposeForm extends ConsumerStatefulWidget {
  const _ComposeForm({this.to});

  /// Filled in at the start.
  final _Recipient? to;

  @override
  ConsumerState<_ComposeForm> createState() => _ComposeFormState();
}

/// One address of a contact.
typedef _Recipient = ({String name, String address});

String _label(_Recipient r) =>
    r.name.isEmpty ? r.address : '${r.name} <${r.address}>';

class _ComposeFormState extends ConsumerState<_ComposeForm> {
  late final _to = TextEditingController(
    text: widget.to == null ? null : _label(widget.to!),
  );
  final _toFocus = FocusNode();
  final _ccText = TextEditingController();
  final _ccFocus = FocusNode();
  final _cc = <_Recipient>[];
  final _files = <MailAttachment>[];
  bool _picking = false;
  final _subject = TextEditingController();
  final _text = TextEditingController();
  bool _savedToSent = true;

  @override
  void dispose() {
    _to.dispose();
    _toFocus.dispose();
    _ccText.dispose();
    _ccFocus.dispose();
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
  _Recipient? _recipient(TextEditingController field) {
    final text = field.text.trim().toLowerCase();
    return _recipients()
        .where((r) => r.address == text || _label(r).toLowerCase() == text)
        .firstOrNull;
  }

  Future<String> _send() async {
    final to = _recipient(_to)!.address;
    final cc = {for (final r in _cc) r.address, ?_recipient(_ccText)?.address}
      ..remove(to);
    _savedToSent = await ref
        .read(inboxProvider.notifier)
        .send(
          to: to,
          cc: cc.toList(),
          subject: _subject.text.trim(),
          text: _text.text,
          attachments: List.of(_files),
        );
    return to;
  }

  void _changed(VoidCallback change) {
    setState(change);
    ref.read(unsavedChangesProvider.notifier).set(true);
  }

  void _addCc(_Recipient recipient) {
    _changed(() {
      if (!_cc.contains(recipient)) _cc.add(recipient);
    });
    _ccText.clear();
    _ccFocus.requestFocus(); // for the next one
  }

  Future<void> _attach() async {
    final messenger = ScaffoldMessenger.of(context);
    void refuse(String message) {
      if (!messenger.mounted) return; // the form was closed meanwhile
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }

    setState(() => _picking = true);
    try {
      final picked = await ref.read(filePickerProvider)();
      if (picked.isEmpty || !mounted) return;
      final size =
          _files.fold<int>(0, (sum, f) => sum + f.bytes.length) +
          picked.fold<int>(0, (sum, f) => sum + f.size);
      if (size > _maxAttachments) {
        return refuse(
          'Attachments can be ${formatBytes(_maxAttachments)} together; these '
          'are ${formatBytes(size)}',
        );
      }
      final files = [
        for (final file in picked) (name: file.name, bytes: await file.read()),
      ];
      if (mounted) _changed(() => _files.addAll(files));
    } catch (e) {
      refuse('Could not attach the file: $e');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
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
          _ContactField(
            label: 'To',
            helper: contacts.hasError
                ? 'Your contacts could not be loaded'
                : 'A contact with an email address',
            controller: _to,
            focusNode: _toFocus,
            options: (text) => _recipients().where(
              (r) => _label(r).toLowerCase().contains(text),
            ),
            validator: () => _recipient(_to) != null,
          ),
          if (_cc.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final r in _cc)
                  InputChip(
                    label: Text(r.name.isEmpty ? r.address : r.name),
                    tooltip: r.address,
                    deleteButtonTooltipMessage: 'Remove ${_label(r)}',
                    onDeleted: () => _changed(() => _cc.remove(r)),
                  ),
              ],
            ),
          _ContactField(
            label: 'Cc',
            helper: 'Optional; choose one or more contacts',
            controller: _ccText,
            focusNode: _ccFocus,
            // Not all of them right after one was chosen.
            options: (text) => text.isEmpty
                ? const []
                : _recipients().where(
                    (r) =>
                        !_cc.contains(r) &&
                        _label(r).toLowerCase().contains(text),
                  ),
            onSelected: _addCc,
            validator: () =>
                _ccText.text.trim().isEmpty || _recipient(_ccText) != null,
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
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: _picking ? null : _attach,
                icon: BusyIcon(Ph.paperclip, busy: _picking),
                label: const Text('Attach files'),
              ),
              for (final (i, file) in _files.indexed)
                InputChip(
                  label: Text(
                    '${file.name} (${formatBytes(file.bytes.length)})',
                    overflow: TextOverflow.ellipsis,
                  ),
                  deleteButtonTooltipMessage: 'Remove ${file.name}',
                  onDeleted: () => _changed(() => _files.removeAt(i)),
                ),
            ],
          ),
        ]),
      ],
    );
  }
}

/// A text field that suggests contacts.
class _ContactField extends StatelessWidget {
  const _ContactField({
    required this.label,
    required this.helper,
    required this.controller,
    required this.focusNode,
    required this.options,
    required this.validator,
    this.onSelected,
  });

  final String label;
  final String helper;
  final TextEditingController controller;
  final FocusNode focusNode;

  /// The contacts for a text in lower case.
  final Iterable<_Recipient> Function(String text) options;
  final bool Function() validator;
  final ValueChanged<_Recipient>? onSelected;

  @override
  Widget build(BuildContext context) => Autocomplete<_Recipient>(
    textEditingController: controller,
    focusNode: focusNode,
    displayStringForOption: _label,
    optionsBuilder: (value) => options(value.text.trim().toLowerCase()),
    onSelected: onSelected,
    fieldViewBuilder: (context, controller, focusNode, onSubmitted) =>
        TextFormField(
          controller: controller,
          focusNode: focusNode,
          autocorrect: false,
          keyboardType: TextInputType.emailAddress,
          onFieldSubmitted: (_) => onSubmitted(),
          decoration: InputDecoration(labelText: label, helperText: helper),
          validator: (_) =>
              validator() ? null : 'Choose a contact with an email address',
        ),
  );
}
