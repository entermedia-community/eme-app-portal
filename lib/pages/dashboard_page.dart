import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/ph.dart';
import '../providers/customers_provider.dart';
import 'client_detail_dialog.dart';

/// The dashboard: the 20 most recent activities across all clients,
/// newest first. Tapping an activity (or the client name on it) opens
/// the client detail dialog, on the Activity tab (or the Details tab).
class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final activitiesAsync = ref.watch(recentActivityProvider);

    return Scaffold(
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: theme.colorScheme.surfaceContainerHighest,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Icon(Ph.pulse, size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'The 20 most recent activities. Tap one to open the client.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                IconButton(
                  icon: const Icon(Ph.arrowClockwise, size: 18),
                  tooltip: 'Refresh',
                  onPressed: () => ref.invalidate(recentActivityProvider),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(recentActivityProvider);
                await ref.read(recentActivityProvider.future);
              },
              child: activitiesAsync.when(
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Ph.warning, size: 48),
                        const SizedBox(height: 12),
                        Text(
                          'Could not load recent activity',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$e',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: () =>
                              ref.invalidate(recentActivityProvider),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                ),
                data: (activities) {
                  if (activities.isEmpty) {
                    return ListView(
                      children: [
                        const SizedBox(height: 96),
                        Icon(Ph.clock,
                            size: 56, color: theme.colorScheme.outline),
                        const SizedBox(height: 16),
                        const Center(
                            child: Text('No activity recorded yet.')),
                      ],
                    );
                  }
                  return ListView.separated(
                    itemCount: activities.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, i) =>
                        _RecentActivityTile(item: activities[i]),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One recent activity row: operation icon, the client name and the
/// activity note. Tapping the row opens the client dialog on the
/// Activity tab; tapping the client name opens it on the Details tab.
class _RecentActivityTile extends ConsumerWidget {
  const _RecentActivityTile({required this.item});

  final RecentActivity item;

  static const _months = <String>[
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  String _formatDate(DateTime? date) {
    if (date == null) return '';
    final local = date.toLocal();
    final time =
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    return '${_months[local.month - 1]} ${local.day}, ${local.year} · $time';
  }

  IconData get _icon => switch (item.activity.operation) {
        'note' => Ph.note,
        'call' => Ph.phone,
        'email' => Ph.envelope,
        'task' => Ph.checkSquare,
        'entitiesaved' => Ph.arrowClockwise,
        'assetsadded' => Ph.fileText,
        _ => Ph.clock,
      };

  void _open(BuildContext context, WidgetRef ref, {required int tab}) {
    final client = item.client;
    if (client == null) return;
    showClientDetailDialog(context, ref, client, initialTab: tab);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final activity = item.activity;
    final client = item.client;

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: theme.colorScheme.secondaryContainer,
        child: Icon(
          _icon,
          size: 18,
          color: theme.colorScheme.onSecondaryContainer,
        ),
      ),
      title: client == null
          ? Text(
              'Unknown client',
              style: theme.textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w600),
            )
          // Tapping the client name opens the Details tab of the dialog.
          : GestureDetector(
              onTap: () => _open(context, ref, tab: 0),
              child: Text(
                client.name,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.primary,
                  decoration: TextDecoration.underline,
                  decorationColor: theme.colorScheme.primary,
                ),
              ),
            ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              [
                activity.operationLabel,
                if (activity.details.isNotEmpty) activity.details,
              ].join(' · '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              [
                _formatDate(activity.date),
                if (activity.user != null && activity.user!.name.isNotEmpty)
                  activity.user!.name,
              ].where((s) => s.isNotEmpty).join(' · '),
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.outline),
            ),
          ),
        ],
      ),
      trailing: const Icon(Ph.caretRight, size: 18),
      // Tapping anywhere else on the row opens the dialog on the
      // Activity tab, where this activity is in context.
      onTap: () => _open(context, ref, tab: 1),
    );
  }
}
