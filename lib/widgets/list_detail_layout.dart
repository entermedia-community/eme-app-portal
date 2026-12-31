import 'package:material_ui/material_ui.dart';

import '../core/ph.dart';

/// Window width from which lists are tables with a panel beside them.
const wideLayoutWidth = 1100.0;

bool isWideLayout(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= wideLayoutWidth;

/// A list with the opened record beside it, or on top of it on small screens.
class ListDetailLayout extends StatelessWidget {
  const ListDetailLayout({super.key, required this.list, this.detail});

  final Widget list;
  final Widget? detail;

  @override
  Widget build(BuildContext context) {
    final detail = this.detail;
    if (isWideLayout(context)) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: list),
          if (detail != null) ...[
            const VerticalDivider(),
            SizedBox(width: 420, child: detail),
          ],
        ],
      );
    }
    // The list stays alive below, so it keeps its scroll position.
    return IndexedStack(
      index: detail == null ? 0 : 1,
      sizing: StackFit.expand,
      children: [list, detail ?? const SizedBox.shrink()],
    );
  }
}

/// Top of a record's panel: name, status and the way back to the list.
class DetailHeader extends StatelessWidget {
  const DetailHeader({
    super.key,
    required this.title,
    required this.onClose,
    this.badge,
    this.backTooltip = 'Back to the list',
  });

  final String title;
  final Widget? badge;
  final VoidCallback onClose;

  /// Of the back button on small screens.
  final String backTooltip;

  @override
  Widget build(BuildContext context) {
    final wide = isWideLayout(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(wide ? 20 : 4, 12, 8, 8),
      child: Row(
        children: [
          if (!wide)
            IconButton(
              icon: const Icon(Ph.arrowLeft, size: 20),
              tooltip: backTooltip,
              onPressed: onClose,
            ),
          Flexible(
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          if (badge != null) ...[const SizedBox(width: 12), badge!],
          if (wide) ...[
            const Spacer(),
            IconButton(
              icon: const Icon(Ph.x, size: 20),
              tooltip: 'Close',
              onPressed: onClose,
            ),
          ],
        ],
      ),
    );
  }
}

/// Label over value in a record's panel.
class DetailField extends StatelessWidget {
  const DetailField({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          SelectableText(
            value.isEmpty ? '–' : value,
            style: theme.textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
