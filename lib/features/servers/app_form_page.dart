import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/emeapp_record.dart';
import '../../models/emeserver_record.dart';
import '../../providers/portal_provider.dart';
import '../../widgets/record_form.dart';
import '../../widgets/ref_picker.dart';
import 'portal_form_gate.dart';

/// Creates an app on the server with [serverId], or edits the app [appId].
class AppFormPage extends StatelessWidget {
  const AppFormPage({super.key, required this.serverId, this.appId});

  final String serverId;
  final String? appId;

  @override
  Widget build(BuildContext context) {
    final id = appId;
    return PortalFormGate(
      title: id == null ? 'New app' : 'Edit app',
      builder: (portal) {
        final app = id == null ? null : portal.appById(id);
        final server = portal.serverById(serverId);
        if (id != null && app == null || server == null) return null;
        return _AppForm(portal: portal, server: server, app: app);
      },
    );
  }
}

class _AppForm extends ConsumerStatefulWidget {
  const _AppForm({required this.portal, required this.server, this.app});

  final PortalData portal;
  final EmeserverRecord server;
  final EmeappRecord? app;

  @override
  ConsumerState<_AppForm> createState() => _AppFormState();
}

class _AppFormState extends ConsumerState<_AppForm> {
  late final EmeappRecord? _app = widget.app;
  late final _name = TextEditingController(text: _app?.name);
  late final _path = TextEditingController(text: _app?.appPath);
  late final _description = TextEditingController(text: _app?.description);
  late Set<RecordRef> _servers =
      _app?.servers.toSet() ??
      {RecordRef(id: widget.server.id, name: widget.server.name)};

  @override
  void dispose() {
    _name.dispose();
    _path.dispose();
    _description.dispose();
    super.dispose();
  }

  /// An edit sends every field so that cleared ones are cleared on the
  /// server too; a new record only those with a value.
  Map<String, dynamic> _formData() {
    final fields = <String, dynamic>{
      'name': _name.text.trim(),
      'apppath': _path.text.trim(),
      'longcaption': _description.text.trim(),
      'emeserver': [
        for (final s in _servers) {'id': s.id},
      ],
    };
    if (_app == null) {
      fields.removeWhere((_, v) => v == '' || (v is List && v.isEmpty));
    }
    return fields;
  }

  @override
  Widget build(BuildContext context) {
    final isNew = _app == null;
    return RecordFormPage(
      title: isNew ? 'New app' : 'Edit app',
      saveLabel: isNew ? 'Create app' : 'Save changes',
      savedMessage: isNew ? 'App created' : 'App saved',
      onSave: () => ref
          .read(portalDataProvider.notifier)
          .saveApp(id: _app?.id, data: _formData()),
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
            controller: _description,
            decoration: const InputDecoration(
              labelText: 'Description',
              alignLabelWithHint: true,
            ),
            maxLines: 3,
          ),
        ]),
        FormSection('Address', [
          TextFormField(
            controller: _path,
            decoration: const InputDecoration(
              labelText: 'App path',
              hintText: '/site/portal',
              helperText: 'Optional. Defaults to /site/<lowercased name>',
              helperMaxLines: 2,
            ),
          ),
          MultiRefPicker(
            label: 'Servers',
            options: [
              for (final s in widget.portal.servers)
                RecordRef(id: s.id, name: s.name),
            ],
            selected: _servers,
            onChanged: (set) {
              setState(() => _servers = set);
              ref.read(unsavedChangesProvider.notifier).set(true);
            },
          ),
        ]),
      ],
    );
  }
}
