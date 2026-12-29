import 'package:material_ui/material_ui.dart';

import '../core/ph.dart';

class AppColumn<T> {
  const AppColumn({
    required this.label,
    required this.cell,
    this.flex = 2,
    this.minTableWidth = 0,
    this.ascending,
    this.onSort,
  });

  final String label;
  final Widget Function(T row) cell;
  final int flex;

  /// The column is left out while the table is narrower than this.
  final double minTableWidth;

  /// Direction when the table is sorted by this column, else null.
  final bool? ascending;
  final VoidCallback? onSort;
}

/// Compact table whose rows open a record.
class AppTable<T> extends StatelessWidget {
  const AppTable({
    super.key,
    required this.columns,
    required this.rows,
    required this.isSelected,
    required this.onTap,
  });

  final List<AppColumn<T>> columns;
  final List<T> rows;
  final bool Function(T row) isSelected;
  final ValueChanged<T> onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final visible = [
          for (final c in columns)
            if (constraints.maxWidth >= c.minTableWidth) c,
        ];
        Widget line(Widget Function(AppColumn<T>) build) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              for (final (i, c) in visible.indexed) ...[
                if (i > 0) const SizedBox(width: 16),
                Expanded(
                  flex: c.flex,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: build(c),
                  ),
                ),
              ],
            ],
          ),
        );

        return Column(
          children: [
            SizedBox(height: 40, child: line((c) => _HeaderCell(column: c))),
            const Divider(),
            Expanded(
              child: ListView.separated(
                itemCount: rows.length,
                separatorBuilder: (_, _) => const Divider(),
                itemBuilder: (context, i) {
                  final row = rows[i];
                  final selected = isSelected(row);
                  return Semantics(
                    selected: selected,
                    button: true,
                    child: Material(
                      color: selected
                          ? scheme.primary.withValues(alpha: 0.12)
                          : Colors.transparent,
                      child: InkWell(
                        onTap: () => onTap(row),
                        child: SizedBox(
                          height: 52,
                          child: line((c) => c.cell(row)),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _HeaderCell extends StatelessWidget {
  const _HeaderCell({required this.column});

  final AppColumn<Object?> column;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ascending = column.ascending;
    final label = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            column.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelMedium?.copyWith(
              color: ascending == null
                  ? theme.colorScheme.onSurfaceVariant
                  : theme.colorScheme.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (ascending != null) ...[
          const SizedBox(width: 4),
          Icon(
            ascending ? Ph.arrowUp : Ph.arrowDown,
            size: 14,
            semanticLabel: ascending ? 'A to Z' : 'Z to A',
          ),
        ],
      ],
    );
    if (column.onSort == null) return label;
    return Tooltip(
      message: 'Sort by ${column.label.toLowerCase()}',
      child: InkWell(
        onTap: column.onSort,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: label,
        ),
      ),
    );
  }
}

/// A one-line text cell.
class TextCell extends StatelessWidget {
  const TextCell(this.text, {super.key, this.strong = false});

  final String text;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      text.isEmpty ? '–' : text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.bodyMedium?.copyWith(
        fontWeight: strong ? FontWeight.w600 : null,
        color: strong ? null : theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}
