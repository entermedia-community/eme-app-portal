import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ph.dart';
import '../../models/emeserver_record.dart';
import '../../models/newclient_record.dart';
import '../../providers/customers_provider.dart';
import '../../widgets/form_dialog.dart';
import '../../widgets/record_form.dart';
import '../../widgets/ref_picker.dart';
import '../../widgets/states.dart';

/// Creates a contact, or edits the one with [contactId].
class ContactFormPage extends ConsumerWidget {
  const ContactFormPage({super.key, this.contactId});

  final String? contactId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = contactId;
    if (id == null) return const _ContactForm();
    Widget page(Widget body) =>
        FormFrame.message(title: 'Edit contact', message: body);
    return ref
        .watch(clientProvider(id))
        .when(
          // A refresh must not throw away a form being filled in.
          skipError: true,
          skipLoadingOnReload: true,
          loading: () => page(const LoadingState()),
          error: (e, _) => page(
            ErrorState(
              title: 'Could not load the contact',
              error: e,
              onRetry: () => ref.invalidate(clientProvider(id)),
            ),
          ),
          data: (contact) => contact == null
              ? page(
                  const EmptyState(
                    icon: Ph.users,
                    title: 'This contact does not exist',
                  ),
                )
              : _ContactForm(contact: contact),
        );
  }
}

class _ContactForm extends ConsumerStatefulWidget {
  const _ContactForm({this.contact});

  final NewClientRecord? contact;

  @override
  ConsumerState<_ContactForm> createState() => _ContactFormState();
}

class _ContactFormState extends ConsumerState<_ContactForm> {
  // The record as it was opened; a refresh does not overwrite the fields.
  late final NewClientRecord? _contact = widget.contact;
  late final _name = TextEditingController(text: _contact?.name);
  late final _email = TextEditingController(text: _contact?.email);
  late final _phone = TextEditingController(text: _contact?.phoneNumber);
  late final _note = TextEditingController(text: _contact?.note);

  /// The picked AiProfessional. For a new contact it is the one the user owns,
  /// until they pick one ([_picked]).
  late RecordRef? _professional = _contact?.aiProfessional;
  late bool _picked = _contact != null;

  @override
  void dispose() {
    for (final controller in [_name, _email, _phone, _note]) {
      controller.dispose();
    }
    super.dispose();
  }

  Map<String, dynamic> _textFields() => {
    'name': _name.text.trim(),
    'email': _email.text.trim(),
    'phonenumber': _phone.text.trim(),
    'longcaption': _note.text.trim(),
  };

  Map<String, dynamic> _newData(RecordRef? professional) => {
    ..._textFields(),
    // Becomes Active with the first logged activity.
    'clientstatus': 'No activity',
    if (professional != null) 'emeaiprofessional': {'id': professional.id},
  }..removeWhere((_, value) => value == '');

  Future<String> _save() async {
    final contact = _contact;
    if (contact != null) {
      final professional = _professional;
      await ref.read(customersDataProvider.notifier).updateContact(contact.id, {
        // Also the empty ones: that clears them.
        ..._textFields(),
        if (professional != contact.aiProfessional)
          'emeaiprofessional': professional == null
              ? null
              : {'id': professional.id},
      });
      return contact.id;
    }
    var professional = _professional;
    if (!_picked) {
      // Saved before the list arrived: wait for it.
      final data = await ref.read(customersDataProvider.future);
      professional = data.ownProfessional;
    }
    return ref
        .read(customersDataProvider.notifier)
        .createContact(_newData(professional));
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(customersDataProvider);
    final isNew = _contact == null;
    return RecordFormPage(
      title: isNew ? 'New contact' : 'Edit contact',
      saveLabel: isNew ? 'Create contact' : 'Save changes',
      savedMessage: isNew ? 'Contact created' : 'Contact saved',
      onSave: _save,
      onSaved: isNew
          ? (id) => context.go('/customers/${Uri.encodeComponent(id)}')
          : null,
      sections: [
        FormSection('Contact', [
          TextFormField(
            controller: _name,
            decoration: const InputDecoration(
              labelText: 'Name',
              helperText: 'Required',
            ),
            validator: (v) =>
                (v ?? '').trim().isEmpty ? 'Name is required' : null,
          ),
          TextFormField(
            controller: _email,
            decoration: const InputDecoration(
              labelText: 'Email',
              helperText: 'Mail from this address shows up in the Mailbox',
            ),
            keyboardType: TextInputType.emailAddress,
            validator: (v) {
              final text = (v ?? '').trim();
              // An imported address must not block editing the other fields.
              return text.isEmpty ||
                      text == _contact?.email.trim() ||
                      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text)
                  ? null
                  : 'Enter a valid email address';
            },
          ),
          TextFormField(
            controller: _phone,
            decoration: const InputDecoration(labelText: 'Phone'),
            keyboardType: TextInputType.phone,
          ),
          TextFormField(
            controller: _note,
            decoration: const InputDecoration(
              labelText: 'Note',
              alignLabelWithHint: true,
            ),
            maxLines: 3,
          ),
        ]),
        FormSection('Assignment', [
          RefPicker(
            label: data.hasError
                ? 'AiProfessional (could not be loaded)'
                : 'AiProfessional',
            options: data.value?.professionals ?? const [],
            selected: _picked ? _professional : data.value?.ownProfessional,
            onChanged: (r) => setState(() {
              _picked = true;
              _professional = r;
            }),
          ),
        ]),
      ],
    );
  }
}
