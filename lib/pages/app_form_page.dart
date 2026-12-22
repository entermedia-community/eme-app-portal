import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/ph.dart';
import '../models/emeapp_record.dart';
import '../models/emeserver_record.dart';
import '../providers/portal_provider.dart';

/// Form for creating a new emeapp record, or for editing an existing one
/// when [app] is given. [initialServer] pre-selects a server when the form
/// is opened from a server card. In edit mode every editable field is always
/// sent on save, so cleared values persist.
class AppFormPage extends ConsumerStatefulWidget {
  const AppFormPage({super.key, this.app, this.initialServer});

  /// The record to edit; null means "create a new app".
  final EmeappRecord? app;

  /// Server pre-selected when creating an app from a server card.
  final EmeserverRecord? initialServer;

  bool get isEdit => app != null;

  @override
  ConsumerState<AppFormPage> createState() => _AppFormPageState();
}

class _AppFormPageState extends ConsumerState<AppFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name =
      TextEditingController(text: widget.app?.name ?? '');
  late final TextEditingController _path =
      TextEditingController(text: widget.app?.appPath ?? '');
  late final TextEditingController _description =
      TextEditingController(text: widget.app?.description ?? '');

  final Set<RecordRef> _servers = {};
  bool _saving = false;
  bool _initialized = false;

  @override
  void dispose() {
    _name.dispose();
    _path.dispose();
    _description.dispose();
    super.dispose();
  }

  /// Pre-fill the server selections once the picklists are loaded, matching
  /// stored ids against the available options.
  void _initSelections(PortalData portal) {
    if (_initialized) return;
    _initialized = true;
    for (final s in widget.app?.servers ?? const <RecordRef>[]) {
      final match = portal.servers.where((o) => o.id == s.id).firstOrNull;
      _servers.add(
        match == null ? s : RecordRef(id: match.id, name: match.name),
      );
    }
    final initial = widget.initialServer;
    if (initial != null && widget.app == null) {
      _servers.add(RecordRef(id: initial.id, name: initial.name));
    }
  }

  @override
  Widget build(BuildContext context) {
    final portal = ref.watch(portalDataProvider).value;
    if (portal != null) _initSelections(portal);

    final serverOptions = (portal?.servers ?? const <EmeserverRecord>[])
        .map((s) => RecordRef(id: s.id, name: s.name))
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEdit ? 'Edit app' : 'New app'),
      ),
      body: portal == null
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  TextFormField(
                    controller: _name,
                    decoration: const InputDecoration(
                      labelText: 'Name',
                      helperText: 'Required. The app is published at '
                          '/site/<lowercased name>',
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Name is required' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _path,
                    decoration: const InputDecoration(
                      labelText: 'App path',
                      helperText: 'Optional. Where the app is published on '
                          'the server, e.g. /site/portal. Defaults to '
                          '/site/<lowercased name>',
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _description,
                    decoration: const InputDecoration(labelText: 'Description'),
                    maxLines: 3,
                  ),
                  const SizedBox(height: 16),
                  _MultiRefDropdown(
                    label: 'Servers',
                    options: serverOptions,
                    selected: _servers,
                    onChanged: (set) => setState(() {
                      _servers
                        ..clear()
                        ..addAll(set);
                    }),
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: _saving
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(widget.isEdit ? Ph.floppyDisk : Ph.plus),
                    label: Text(_saving
                        ? 'Saving...'
                        : widget.isEdit
                            ? 'Save changes'
                            : 'Create app'),
                  ),
                ],
              ),
            ),
    );
  }

  /// The fields to send on save. In edit mode every editable field is
  /// included so cleared values overwrite the stored ones; in create mode
  /// only non-empty values are sent.
  Map<String, dynamic> _formData() {
    final servers = _servers.map((s) => {'id': s.id}).toList();
    final description = _description.text.trim();
    final path = _path.text.trim();

    if (!widget.isEdit) {
      return {
        'name': _name.text.trim(),
        if (path.isNotEmpty) 'apppath': path,
        if (description.isNotEmpty) 'longcaption': description,
        if (servers.isNotEmpty) 'emeserver': servers,
      };
    }

    return {
      'name': _name.text.trim(),
      'apppath': path,
      'longcaption': description,
      'emeserver': servers,
    };
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      final data = _formData();
      final app = widget.app;
      await ref.read(portalDataProvider.notifier).saveApp(
            id: app?.id,
            data: data,
          );
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(app == null ? 'App created' : 'App saved'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.isEdit ? 'Could not save app: $e' : 'Could not create app: $e',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

/// Multi-choice dropdown over `{id, name}` records, shown as chips.
class _MultiRefDropdown extends StatelessWidget {
  const _MultiRefDropdown({
    required this.label,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final String label;
  final List<RecordRef> options;
  final Set<RecordRef> selected;
  final ValueChanged<Set<RecordRef>> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: options.isEmpty
          ? null
          : () async {
              final result = await showDialog<Set<RecordRef>>(
                context: context,
                builder: (context) => _MultiSelectDialog(
                  label: label,
                  options: options,
                  selected: selected,
                ),
              );
              if (result != null) onChanged(result);
            },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: const Icon(Ph.caretDown),
        ),
        child: Wrap(
          spacing: 4,
          children: [
            if (selected.isEmpty)
              Text(options.isEmpty ? 'None available' : 'Select...',
                  style: Theme.of(context).textTheme.bodyMedium)
            else
              for (final r in selected)
                Chip(label: Text(r.name)),
          ],
        ),
      ),
    );
  }
}

class _MultiSelectDialog extends StatefulWidget {
  const _MultiSelectDialog({
    required this.label,
    required this.options,
    required this.selected,
  });

  final String label;
  final List<RecordRef> options;
  final Set<RecordRef> selected;

  @override
  State<_MultiSelectDialog> createState() => _MultiSelectDialogState();
}

class _MultiSelectDialogState extends State<_MultiSelectDialog> {
  late final Set<RecordRef> _current = {...widget.selected};

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.label),
      content: SizedBox(
        width: double.maxFinite,
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final o in widget.options)
              CheckboxListTile(
                value: _current.contains(o),
                title: Text(o.name),
                onChanged: (checked) => setState(() {
                  if (checked ?? false) {
                    _current.add(o);
                  } else {
                    _current.remove(o);
                  }
                }),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_current),
          child: const Text('OK'),
        ),
      ],
    );
  }
}