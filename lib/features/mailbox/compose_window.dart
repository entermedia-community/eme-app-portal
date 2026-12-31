import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/ph.dart';
import '../../core/pick_files.dart';
import '../../core/picked_file.dart';
import '../../models/newclient_record.dart';
import '../../providers/compose_provider.dart';
import '../../providers/customers_provider.dart';
import '../../providers/mailbox_provider.dart';
import '../../widgets/record_form.dart';
import '../../widgets/states.dart';

/// Opens the file dialog.
final filePickerProvider = Provider<Future<List<PickedFile>> Function()>(
  (_) => pickFiles,
);

/// All attachments together; the server has the same limit.
const _maxAttachments = 15 * 1024 * 1024;

/// Opens the window for a new email, to the contact with [contactId] if any.
/// There is one window: a draft that is still open is shown again, or replaced
/// when the user agrees.
Future<void> openCompose(
  BuildContext context,
  WidgetRef ref, [
  String? contactId,
]) async {
  final compose = ref.read(composeProvider.notifier);
  final draft = ref.read(composeProvider);
  if (draft != null && (draft.changed || draft.sending)) {
    compose.setMinimized(false);
    if (draft.sending || contactId == null || contactId == draft.contactId) {
      return;
    }
    final discard = await confirmDiscard(
      context,
      title: 'Discard your draft?',
      message: 'You are still writing another email.',
    );
    if (!discard) return;
  }
  compose.start(contactId);
}

const _windowWidth = 560.0;
const _windowHeight = 660.0;

/// The email being written, in the bottom left corner of the page. It fills a
/// small window, and is a bar when minimized. The page around it can be used.
class ComposeWindow extends ConsumerWidget {
  const ComposeWindow({
    super.key,
    required this.left,
    required this.barBottom,
    required this.fullScreen,
  });

  /// Space for the navigation beside it, and below the bar.
  final double left;
  final double barBottom;
  final bool fullScreen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(composeProvider);
    if (draft == null) return const SizedBox.shrink();
    final fill = fullScreen && !draft.minimized;
    return Padding(
      padding: fill
          ? EdgeInsets.zero
          : EdgeInsets.fromLTRB(
              left + (fullScreen ? 8 : 24),
              24,
              fullScreen ? 8 : 24,
              draft.minimized ? barBottom : 0,
            ),
      child: Align(
        alignment: Alignment.bottomLeft,
        child: ConstrainedBox(
          constraints: fill
              ? const BoxConstraints()
              : BoxConstraints(
                  maxWidth: draft.minimized ? 300 : _windowWidth,
                  maxHeight: _windowHeight,
                ),
          child: TweenAnimationBuilder<double>(
            key: ValueKey(draft.id),
            tween: Tween(begin: 1, end: 0),
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
            builder: (_, hidden, child) => FractionalTranslation(
              translation: Offset(0, hidden),
              child: child,
            ),
            child: Material(
              color: Theme.of(context).colorScheme.surface,
              elevation: fill ? 0 : 12,
              borderRadius: fill
                  ? BorderRadius.zero
                  : const BorderRadius.vertical(top: Radius.circular(16)),
              clipBehavior: Clip.antiAlias,
              child: _ComposeForm(draft: draft),
            ),
          ),
        ),
      ),
    );
  }
}

class _ComposeForm extends ConsumerStatefulWidget {
  const _ComposeForm({required this.draft});

  final ComposeDraft draft;

  @override
  ConsumerState<_ComposeForm> createState() => _ComposeFormState();
}

/// One address of a contact.
typedef _Recipient = ({String name, String address});

String _label(_Recipient r) =>
    r.name.isEmpty ? r.address : '${r.name} <${r.address}>';

class _ComposeFormState extends ConsumerState<_ComposeForm> {
  final _to = TextEditingController();
  final _toFocus = FocusNode();
  final _ccText = TextEditingController();
  final _ccFocus = FocusNode();
  final _cc = <_Recipient>[];
  final _files = <MailAttachment>[];
  bool _picking = false;
  final _subject = TextEditingController();
  final _subjectFocus = FocusNode();
  final _text = TextEditingController();
  bool _savedToSent = true;

  /// Of the window, for messages about the draft.
  final _messenger = GlobalKey<ScaffoldMessengerState>();

  /// The contact it is for is filled in. Stays true, so loading the contacts
  /// again never takes the form away.
  late bool _ready = widget.draft.contactId == null;

  ComposeNotifier get _compose => ref.read(composeProvider.notifier);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      (widget.draft.contactId == null ? _toFocus : _subjectFocus)
          .requestFocus();
    });
  }

  @override
  void dispose() {
    _to.dispose();
    _toFocus.dispose();
    _ccText.dispose();
    _ccFocus.dispose();
    _subject.dispose();
    _subjectFocus.dispose();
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
    final compose = _compose..setSending(true);
    try {
      _savedToSent = await ref
          .read(inboxProvider.notifier)
          .send(
            to: to,
            cc: cc.toList(),
            subject: _subject.text.trim(),
            text: _text.text,
            attachments: List.of(_files),
          );
    } catch (_) {
      compose.setMinimized(false); // to show the error
      rethrow;
    } finally {
      compose.setSending(false);
    }
    return to;
  }

  void _changed(VoidCallback change) {
    setState(change);
    _compose.setChanged(true);
  }

  void _addCc(_Recipient recipient) {
    _changed(() {
      if (!_cc.contains(recipient)) _cc.add(recipient);
    });
    _ccText.clear();
    _ccFocus.requestFocus(); // for the next one
  }

  Future<void> _attach() async {
    // The state is gone when the draft was closed meanwhile.
    void refuse(String message) =>
        _messenger.currentState?.showSnackBar(SnackBar(content: Text(message)));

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
    _compose.close();
  }

  Future<void> _close() async {
    final compose = _compose;
    if (widget.draft.changed &&
        !await confirmDiscard(
          context,
          title: 'Discard your draft?',
          message: 'This email is not sent.',
        )) {
      return;
    }
    compose.close();
  }

  @override
  Widget build(BuildContext context) {
    final contacts = ref.watch(allClientsProvider);
    if (!_ready && !contacts.isLoading) {
      _ready = true;
      final contact = contacts.value?[widget.draft.contactId];
      final address = contact?.addresses.firstOrNull;
      if (address != null) {
        _to.text = _label((name: contact!.name, address: address));
      }
    }
    final minimized = widget.draft.minimized;
    final theme = Theme.of(context);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            _compose.setMinimized(true),
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _header(theme),
          Flexible(
            child: Offstage(
              offstage: minimized,
              child: ExcludeFocus(
                excluding: minimized,
                // Its own messenger and scaffold: messages show in the window.
                child: ScaffoldMessenger(
                  key: _messenger,
                  child: Theme(
                    data: theme.copyWith(
                      // In the footer, beside the button to press again.
                      snackBarTheme: const SnackBarThemeData(
                        behavior: SnackBarBehavior.floating,
                        insetPadding: EdgeInsets.fromLTRB(16, 0, 152, 12),
                      ),
                    ),
                    child: Scaffold(
                      backgroundColor: Colors.transparent,
                      body: _ready ? _form(contacts) : const LoadingState(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(ThemeData theme) {
    final minimized = widget.draft.minimized;
    void toggle() => _compose.setMinimized(!minimized);
    return Material(
      color: theme.colorScheme.surfaceContainerHigh,
      child: InkWell(
        onTap: toggle,
        child: SafeArea(
          top: !minimized,
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
            child: Row(
              children: [
                Expanded(
                  child: ListenableBuilder(
                    listenable: _subject,
                    builder: (_, _) {
                      final subject = _subject.text.trim();
                      return Text(
                        widget.draft.sending
                            ? 'Sending...'
                            : subject.isEmpty
                            ? 'New email'
                            : subject,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall,
                      );
                    },
                  ),
                ),
                IconButton(
                  icon: Icon(minimized ? Ph.caretUp : Ph.minus, size: 18),
                  tooltip: minimized ? 'Open draft' : 'Minimize',
                  onPressed: toggle,
                ),
                IconButton(
                  icon: const Icon(Ph.x, size: 18),
                  tooltip: 'Close draft',
                  // An email on its way cannot be called back.
                  onPressed: widget.draft.sending ? null : _close,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _form(AsyncValue<Map<String, NewClientRecord>> contacts) {
    return RecordFormPage(
      title: '',
      onUnsaved: _compose.setChanged,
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
                : 'The name or email address of a contact',
            controller: _to,
            focusNode: _toFocus,
            options: (text) => text.isEmpty
                ? const []
                : _recipients().where(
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
            focusNode: _subjectFocus,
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
