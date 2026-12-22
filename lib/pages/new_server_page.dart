import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/ph.dart';
import '../models/emeserver_record.dart';
import '../providers/portal_provider.dart';

/// Form for creating a new emeserver record.
class NewServerPage extends ConsumerStatefulWidget {
  const NewServerPage({super.key});

  @override
  ConsumerState<NewServerPage> createState() => _NewServerPageState();
}

class _NewServerPageState extends ConsumerState<NewServerPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _subtitle = TextEditingController();
  final _description = TextEditingController();
  final _url = TextEditingController();
  final _memberCount = TextEditingController(text: '0');

  RecordRef? _host;
  final Set<RecordRef> _professionals = {};
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _subtitle.dispose();
    _description.dispose();
    _url.dispose();
    _memberCount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final portal = ref.watch(portalDataProvider).value;

    return Scaffold(
      appBar: AppBar(title: const Text('New server')),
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
                        : const Icon(Ph.check),
                    label: Text(_saving ? 'Saving...' : 'Create server'),
                  ),
                ],
              ),
            ),
    );
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      final data = <String, dynamic>{
        'name': _name.text.trim(),
        if (_subtitle.text.trim().isNotEmpty) 'subtitle': _subtitle.text.trim(),
        if (_description.text.trim().isNotEmpty)
          'serverdescription': _description.text.trim(),
        if (_url.text.trim().isNotEmpty) 'servermediadburl': _url.text.trim(),
        if (_host != null) 'hostmachine': {'id': _host!.id},
        if (_professionals.isNotEmpty)
          'emeaiprofessional':
              _professionals.map((p) => {'id': p.id}).toList(),
        if (_memberCount.text.trim().isNotEmpty)
          'membercount': _memberCount.text.trim(),
      };
      await ref.read(portalDataProvider.notifier).createServer(data);
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Server created')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not create server: $e')),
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
  });

  final String label;
  final List<RecordRef> options;
  final RecordRef? selected;
  final ValueChanged<RecordRef?> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<RecordRef>(
      initialValue: selected,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final o in options)
          DropdownMenuItem(value: o, child: Text(o.name)),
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
