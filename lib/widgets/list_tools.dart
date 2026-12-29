import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/ph.dart';

/// Search box that reports the text once the user pauses typing.
class SearchField extends StatefulWidget {
  const SearchField({
    super.key,
    required this.hint,
    required this.initialText,
    required this.onChanged,
  });

  final String hint;
  final String initialText;
  final ValueChanged<String> onChanged;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  late final _controller = TextEditingController(text: widget.initialText);
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _changed(String text) {
    setState(() {}); // the clear button
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 350),
      () => widget.onChanged(text),
    );
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _controller,
    decoration: InputDecoration(
      hintText: widget.hint,
      isDense: true,
      prefixIcon: const Icon(Ph.magnifyingGlass, size: 20),
      suffixIcon: _controller.text.isEmpty
          ? null
          : IconButton(
              icon: const Icon(Ph.x, size: 18),
              tooltip: 'Clear search',
              onPressed: () {
                _debounce?.cancel();
                setState(_controller.clear);
                widget.onChanged('');
              },
            ),
    ),
    onChanged: _changed,
  );
}

/// One filter: null means "all".
class FilterDropdown extends StatelessWidget {
  const FilterDropdown({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final String? value;

  /// Label per value.
  final Map<String, String> options;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final value = this.value;
    return DropdownButtonFormField<String?>(
      key: ValueKey(value), // the field only reads its value when created
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label, isDense: true),
      items: [
        const DropdownMenuItem(value: null, child: Text('All')),
        // Keep the active filter visible even when no row has it any more.
        for (final MapEntry(key: id, value: name) in {
          ?value: value,
          ...options,
        }.entries)
          DropdownMenuItem(
            value: id,
            child: Text(name, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: onChanged,
    );
  }
}

/// Search and filters in one row, or in two when there is little room.
class ListToolbar extends StatelessWidget {
  const ListToolbar({super.key, required this.search, required this.filters});

  final Widget search;
  final List<Widget> filters;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 720) {
          return Row(
            children: [
              Expanded(child: search),
              for (final filter in filters) ...[
                const SizedBox(width: 12),
                SizedBox(width: 190, child: filter),
              ],
            ],
          );
        }
        return Column(
          children: [
            search,
            const SizedBox(height: 12),
            Row(
              children: [
                for (final (i, filter) in filters.indexed) ...[
                  if (i > 0) const SizedBox(width: 12),
                  Expanded(child: filter),
                ],
              ],
            ),
          ],
        );
      },
    ),
  );
}

/// "12 clients", with a thin bar above it while new rows load.
class ResultCount extends StatelessWidget {
  const ResultCount({super.key, required this.text, this.loading = false});

  final String text;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 2,
            child: loading ? const LinearProgressIndicator() : null,
          ),
          const SizedBox(height: 6),
          Text(
            text,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
