import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/emeserver_record.dart';
import '../../providers/customers_provider.dart';
import '../../widgets/record_form.dart';
import '../../widgets/ref_picker.dart';

/// Creates a contact.
class ContactFormPage extends ConsumerStatefulWidget {
  const ContactFormPage({super.key});

  @override
  ConsumerState<ContactFormPage> createState() => _ContactFormPageState();
}

class _ContactFormPageState extends ConsumerState<ContactFormPage> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _note = TextEditingController();
  RecordRef? _professional;

  @override
  void dispose() {
    for (final controller in [_name, _email, _phone, _note]) {
      controller.dispose();
    }
    super.dispose();
  }

  Map<String, dynamic> _formData() => {
    'name': _name.text.trim(),
    'email': _email.text.trim(),
    'phonenumber': _phone.text.trim(),
    'longcaption': _note.text.trim(),
    // Becomes Active with the first logged activity.
    'clientstatus': 'No activity',
    if (_professional case final professional?)
      'emeaiprofessional': {'id': professional.id},
  }..removeWhere((_, value) => value == '');

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(customersDataProvider);
    return RecordFormPage(
      title: 'New contact',
      saveLabel: 'Create contact',
      savedMessage: 'Contact created',
      onSave: () =>
          ref.read(customersDataProvider.notifier).createContact(_formData()),
      onSaved: (id) => context.go('/customers/${Uri.encodeComponent(id)}'),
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
              return text.isEmpty ||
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
            selected: _professional,
            onChanged: (r) => setState(() => _professional = r),
          ),
        ]),
      ],
    );
  }
}
