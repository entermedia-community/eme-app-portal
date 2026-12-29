import 'package:material_ui/material_ui.dart';

import '../core/ph.dart';
import '../models/activity_record.dart';

IconData activityIcon(String operation) => switch (operation) {
  'note' => Ph.note,
  'call' => Ph.phone,
  'email' => Ph.envelope,
  'task' => Ph.checkSquare,
  'entitiesaved' => Ph.arrowClockwise,
  'assetsadded' => Ph.fileText,
  _ => Ph.clock,
};

/// One activity: its icon, a title, the note, and when and by whom.
class ActivityTile extends StatelessWidget {
  const ActivityTile({
    super.key,
    required this.activity,
    required this.title,
    required this.when,
    this.maxLines,
    this.onTap,
  });

  final ActivityRecord activity;
  final String title;
  final String when;
  final int? maxLines;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        radius: 18,
        backgroundColor: theme.colorScheme.surfaceContainerHigh,
        child: Icon(
          activityIcon(activity.operation),
          size: 18,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      title: Text(
        title,
        style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (activity.details.isNotEmpty)
            Text(
              activity.details,
              maxLines: maxLines,
              overflow: maxLines == null ? null : TextOverflow.ellipsis,
            ),
          Text(
            [
              when,
              activity.user?.name ?? '',
            ].where((s) => s.isNotEmpty).join(' · '),
            style: muted,
          ),
        ],
      ),
    );
  }
}
