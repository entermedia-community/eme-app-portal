import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/ph.dart';
import '../models/emeserver_record.dart';
import '../providers/portal_provider.dart';

/// Form for creating a new emeserver record, or for editing an existing
/// one when [server] is given. In edit mode every editable field is always
/// sent on save, so cleared values persist (the PUT service merges: omitted
/// fields keep their old value, while "" / null / [] clear theirs).
class ServerFormPage extends ConsumerStatefulWidget {
  const ServerFormPage({super.key, this.server});

  /// The record to edit; null means "create a new server".
  final EmeserverRecord? server;

  bool get isEdit => server != null;

  @override
  ConsumerState<ServerFormPage> createState() => _ServerFormPageState();
}

class _ServerFormPageState extends ConsumerState<ServerFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name =
      TextEditingController(text: widget.server?.name ?? '');
  late final TextEditingController _subtitle =
      TextEditingController(text: widget.server?.subtitle ?? '');
  late final TextEditingController _description =
      TextEditingController(text: widget.server?.serverDescription ?? '');
  late final TextEditingController _url =
      TextEditingController(text: widget.server?.serverMediaDbUrl ?? '');
  late final TextEditingController _baseUrl =
      TextEditingController(text: widget.server?.baseUrl ?? '');
  late final TextEditingController _memberCount =
      TextEditingController(text: '${widget.server?.memberCount ?? 0}');

  RecordRef? _host;
  final Set<RecordRef> _professionals = {};
  RecordRef? _status;
  bool _saving = false;
  bool _initialized = false;

  @override
  void dispose() {
    _name.dispose();
    _subtitle.dispose();
    _description.dispose();
    _url.dispose();
    _baseUrl.dispose();
    _memberCount.dispose();
    super.dispose();
  }

  /// Pre-fill the host and professional selections once the picklists are
  /// loaded, matching stored ids against the available options.
  void _initSelections(PortalData portal) {
    if (_initialized) return;
    _initialized = true;
    final host = widget.server?.hostMachine;
    if (host != null) {
      _host = portal.deploymentHosts
          .where((o) => o.id == host.id)
          .firstOrNull ??
          host;
    }
    for (final p in widget.server?.aiProfessionals ?? const <RecordRef>[]) {
      _professionals.add(
        portal.professionals.where((o) => o.id == p.id).firstOrNull ?? p,
      );
    }
    final status = widget.server?.serverStatus;
    if (status != null) {
      _status =
          portal.serverStatuses.where((o) => o.id == status.id).firstOrNull ??
          status;
    }
  }

  @override
  Widget build(BuildContext context) {
    final portal = ref.watch(portalDataProvider).value;
    if (portal != null) _initSelections(portal);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEdit ? 'Edit server' : 'New server'),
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
                      helperText: 'Required',
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Name is required' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _subtitle,
                    decoration: const InputDecoration(labelText: 'Subtitle'),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _description,
                    decoration: const InputDecoration(labelText: 'Description'),
                    maxLines: 3,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _url,
                    decoration: const InputDecoration(
                      labelText: 'Server MediaDB URL',
                      hintText: 'https://example.com/site/mediadb',
                    ),
                    keyboardType: TextInputType.url,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _baseUrl,
                    decoration: const InputDecoration(
                      labelText: 'Base URL',
                      hintText: 'https://example.com',
                    ),
                    keyboardType: TextInputType.url,
                  ),
                  const SizedBox(height: 16),
                  _RefDropdown(
                    label: 'Host machine',
                    options: portal.deploymentHosts,
                    selected: _host,
                    onChanged: (r) => setState(() => _host = r),
                  ),
                  const SizedBox(height: 16),
                  _MultiRefDropdown(
                    label: 'AiProfessionals',
                    options: portal.professionals,
                    selected: _professionals,
                    onChanged: (set) => setState(() {
                      _professionals
                        ..clear()
                        ..addAll(set);
                    }),
                  ),
                  const SizedBox(height: 16),
                  _RefDropdown(
                    label: 'Server Status',
                    options: portal.serverStatuses,
                    selected: _status,
                    allowNone: true,
                    onChanged: (r) => setState(() => _status = r),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _memberCount,
                    decoration: const InputDecoration(labelText: 'Member count'),
                    keyboardType: TextInputType.number,
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return null;
                      return int.tryParse(v.trim()) == null
                          ? 'Must be a number'
                          : null;
                    },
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
                            : 'Create server'),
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
    final host = _host;
    final hostRef = host == null ? null : {'id': host.id};
    final statusRef = _status == null ? null : {'id': _status!.id};
    final professionals =
        _professionals.map((p) => {'id': p.id}).toList();
    final memberCount = _memberCount.text.trim();
    final baseUrl = _baseUrl.text.trim();

    if (!widget.isEdit) {
      return {
        'name': _name.text.trim(),
        if (_subtitle.text.trim().isNotEmpty) 'subtitle': _subtitle.text.trim(),
        if (_description.text.trim().isNotEmpty)
          'serverdescription': _description.text.trim(),
        if (_url.text.trim().isNotEmpty) 'servermediadburl': _url.text.trim(),
        if (baseUrl.isNotEmpty) 'baseurl': baseUrl,
        'hostmachine': ?hostRef,
        if (professionals.isNotEmpty) 'emeaiprofessional': professionals,
        'serverstatus': ?statusRef,
        if (memberCount.isNotEmpty) 'membercount': memberCount,
      };
    }

    return {
      'name': _name.text.trim(),
      'subtitle': _subtitle.text.trim(),
      'serverdescription': _description.text.trim(),
      'servermediadburl': _url.text.trim(),
      'baseurl': baseUrl,
      'hostmachine': hostRef,
      'emeaiprofessional': professionals,
      'serverstatus': statusRef,
      if (memberCount.isNotEmpty) 'membercount': memberCount,
    };
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      final data = _formData();
      final server = widget.server;
      await ref.read(portalDataProvider.notifier).saveServer(
            id: server?.id,
            data: data,
          );
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(server == null ? 'Server created' : 'Server saved'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.isEdit ? 'Could not save server: $e' : 'Could not create server: $e',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

/// Single-choice dropdown over `{id, name}` records.
class _RefDropdown extends StatelessWidget {
  const _RefDropdown({
    required this.label,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.allowNone = false,
  });

  final String label;
  final List<RecordRef> options;
  final RecordRef? selected;
  final ValueChanged<RecordRef?> onChanged;

  /// When true, a "None" entry is offered to clear the selection.
  final bool allowNone;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<RecordRef?>(
      initialValue: selected,
      decoration: InputDecoration(labelText: label),
      items: [
        if (allowNone)
          const DropdownMenuItem<RecordRef?>(value: null, child: Text('None')),
        for (final o in options)
          DropdownMenuItem<RecordRef?>(value: o, child: Text(o.name)),
      ],
      onChanged: onChanged,
    );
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
