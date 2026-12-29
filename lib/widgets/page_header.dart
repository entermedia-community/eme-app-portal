import 'package:material_ui/material_ui.dart';

import '../core/ph.dart';

/// Title row at the top of every main page.
class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    this.onRefresh,
    this.actions = const [],
  });

  final String title;
  final VoidCallback? onRefresh;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ),
        if (onRefresh != null)
          IconButton(
            icon: const Icon(Ph.arrowClockwise, size: 20),
            tooltip: 'Refresh',
            onPressed: onRefresh,
          ),
        for (final action in actions) ...[const SizedBox(width: 8), action],
      ],
    ),
  );
}
