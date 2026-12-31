import 'package:material_ui/material_ui.dart';

import '../core/ph.dart';
import '../models/emeserver_record.dart';

/// Single choice over `{id, name}` records.
class RefPicker extends StatelessWidget {
  const RefPicker({
    super.key,
    required this.label,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.noneLabel = 'None',
    this.validator,
  });

  final String label;
  final List<RecordRef> options;
  final RecordRef? selected;
  final ValueChanged<RecordRef?> onChanged;

  /// Text of the entry that clears the selection; null to have none.
  final String? noneLabel;
  final FormFieldValidator<RecordRef?>? validator;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<RecordRef?>(
    initialValue: selected,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    validator: validator,
    items: [
      if (noneLabel case final label?)
        DropdownMenuItem(value: null, child: Text(label)),
      // A set, so a stored value that is no longer offered stays selectable.
      for (final option in {...options, ?selected})
        DropdownMenuItem(
          value: option,
          child: Text(option.name, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: onChanged,
  );
}

/// Multiple choice over `{id, name}` records, shown as chips.
class MultiRefPicker extends StatelessWidget {
  const MultiRefPicker({
    super.key,
    required this.label,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final String label;
  final List<RecordRef> options;
  final Set<RecordRef> selected;
  final ValueChanged<Set<RecordRef>> onChanged;

  Future<void> _open(BuildContext context) async {
    final result = await showDialog<Set<RecordRef>>(
      context: context,
      builder: (_) => _MultiSelectDialog(
        label: label,
        options: {...options, ...selected}.toList(),
        selected: selected,
      ),
    );
    if (result != null) onChanged(result);
  }

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(8),
    onTap: options.isEmpty ? null : () => _open(context),
    child: InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: const Icon(Ph.caretDown, size: 18),
      ),
      child: selected.isEmpty
          ? Text(options.isEmpty ? 'None available' : 'Select...')
          : Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [for (final r in selected) Chip(label: Text(r.name))],
            ),
    ),
  );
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
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.label),
    content: SizedBox(
      width: 400,
      child: ListView(
        shrinkWrap: true,
        children: [
          for (final option in widget.options)
            CheckboxListTile(
              value: _current.contains(option),
              title: Text(option.name),
              onChanged: (checked) => setState(
                () => checked ?? false
                    ? _current.add(option)
                    : _current.remove(option),
              ),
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
