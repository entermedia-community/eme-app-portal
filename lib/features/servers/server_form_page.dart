import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/emeserver_record.dart';
import '../../providers/portal_provider.dart';
import '../../widgets/record_form.dart';
import '../../widgets/ref_picker.dart';
import 'portal_form_gate.dart';

/// Creates a server, or edits the one with [serverId].
class ServerFormPage extends StatelessWidget {
  const ServerFormPage({super.key, this.serverId});

  final String? serverId;

  @override
  Widget build(BuildContext context) {
    final id = serverId;
    return PortalFormGate(
      title: id == null ? 'New server' : 'Edit server',
      builder: (portal) {
        if (id == null) return _ServerForm(portal: portal);
        final server = portal.serverById(id);
        return server == null
            ? null
            : _ServerForm(portal: portal, server: server);
      },
    );
  }
}

class _ServerForm extends ConsumerStatefulWidget {
  const _ServerForm({required this.portal, this.server});

  final PortalData portal;
  final EmeserverRecord? server;

  @override
  ConsumerState<_ServerForm> createState() => _ServerFormState();
}

class _ServerFormState extends ConsumerState<_ServerForm> {
  // The record as it was opened; a refresh does not overwrite the fields.
  late final EmeserverRecord? _server = widget.server;
  late final _name = TextEditingController(text: _server?.name);
  late final _subtitle = TextEditingController(text: _server?.subtitle);
  late final _description = TextEditingController(
    text: _server?.serverDescription,
  );
  late final _url = TextEditingController(text: _server?.serverMediaDbUrl);
  late final _baseUrl = TextEditingController(text: _server?.baseUrl);
  late final _memberCount = TextEditingController(
    text: '${_server?.memberCount ?? 0}',
  );
  late RecordRef? _host = _server?.hostMachine;
  late RecordRef? _status = _server?.serverStatus;
  late Set<RecordRef> _professionals = {...?_server?.aiProfessionals};

  @override
  void dispose() {
    for (final controller in [
      _name,
      _subtitle,
      _description,
      _url,
      _baseUrl,
      _memberCount,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  /// The fields to send. The server merges: a field that is left out keeps
  /// its value, an empty one is cleared. So an edit sends every field, and a
  /// new record only those with a value.
  Map<String, dynamic> _formData() {
    final memberCount = _memberCount.text.trim();
    final fields = <String, dynamic>{
      'name': _name.text.trim(),
      'subtitle': _subtitle.text.trim(),
      'serverdescription': _description.text.trim(),
      'servermediadburl': _url.text.trim(),
      'baseurl': _baseUrl.text.trim(),
      'hostmachine': _host == null ? null : {'id': _host!.id},
      'emeaiprofessional': [
        for (final p in _professionals) {'id': p.id},
      ],
      'serverstatus': _status == null ? null : {'id': _status!.id},
    };
    if (_server == null) {
      fields.removeWhere(
        (_, v) => v == null || v == '' || (v is List && v.isEmpty),
      );
    }
    if (memberCount.isNotEmpty) fields['membercount'] = memberCount;
    return fields;
  }

  @override
  Widget build(BuildContext context) {
    final portal = widget.portal;
    final isNew = _server == null;
    return RecordFormPage(
      title: isNew ? 'New server' : 'Edit server',
      saveLabel: isNew ? 'Create server' : 'Save changes',
      savedMessage: isNew ? 'Server created' : 'Server saved',
      onSave: () => ref
          .read(portalDataProvider.notifier)
          .saveServer(id: _server?.id, data: _formData()),
      onSaved: isNew
          ? (id) => context.go('/servers/${Uri.encodeComponent(id)}')
          : null,
      sections: [
        FormSection('Basics', [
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
            controller: _subtitle,
            decoration: const InputDecoration(labelText: 'Subtitle'),
          ),
          TextFormField(
            controller: _description,
            decoration: const InputDecoration(
              labelText: 'Description',
              alignLabelWithHint: true,
            ),
            maxLines: 3,
          ),
          TextFormField(
            controller: _memberCount,
            decoration: const InputDecoration(labelText: 'Member count'),
            keyboardType: TextInputType.number,
            validator: (v) {
              final text = (v ?? '').trim();
              return text.isEmpty || int.tryParse(text) != null
                  ? null
                  : 'Must be a number';
            },
          ),
        ]),
        FormSection('Addresses', [
          TextFormField(
            controller: _baseUrl,
            decoration: const InputDecoration(
              labelText: 'Base URL',
              hintText: 'https://example.com',
            ),
            keyboardType: TextInputType.url,
          ),
          TextFormField(
            controller: _url,
            decoration: const InputDecoration(
              labelText: 'Server MediaDB URL',
              hintText: 'https://example.com/site/mediadb',
            ),
            keyboardType: TextInputType.url,
          ),
        ]),
        FormSection('Assignment', [
          RefPicker(
            label: 'Host machine',
            options: portal.deploymentHosts,
            selected: _host,
            onChanged: (r) => setState(() => _host = r),
          ),
          MultiRefPicker(
            label: 'AiProfessionals',
            options: portal.professionals,
            selected: _professionals,
            onChanged: (set) {
              setState(() => _professionals = set);
              ref.read(unsavedChangesProvider.notifier).set(true);
            },
          ),
          RefPicker(
            label: 'Server status',
            options: portal.serverStatuses,
            selected: _status,
            onChanged: (r) => setState(() => _status = r),
          ),
        ]),
      ],
    );
  }
}
