import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/ph.dart';
import '../../models/activity_record.dart';
import '../../providers/customers_provider.dart';
import '../../providers/portal_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/activity_tile.dart';
import '../../widgets/page_header.dart';
import '../../widgets/states.dart';
import '../../widgets/status_badge.dart';

/// Servers and clients by status, and the latest activity. Each block loads
/// and fails on its own.
class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) => Consumer(
    builder: (context, ref, _) => ListView(
      children: [
        PageHeader(
          title: 'Dashboard',
          onRefresh: () {
            ref.invalidate(portalDataProvider);
            ref.invalidate(allClientsProvider);
            ref.invalidate(recentActivityProvider);
          },
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ServerCounts(),
              SizedBox(height: 24),
              _ClientCounts(),
              SizedBox(height: 24),
              _RecentActivity(),
            ],
          ),
        ),
      ],
    ),
  );
}

class _ServerCounts extends ConsumerWidget {
  const _ServerCounts();

  @override
  Widget build(BuildContext context, WidgetRef ref) => _Block(
    title: 'Servers',
    value: ref.watch(portalDataProvider),
    onRetry: () => ref.invalidate(portalDataProvider),
    builder: (portal) {
      final servers = portal.associatedServers;
      final names = {
        for (final s in portal.serverStatuses) s.id: s.name,
        for (final s in servers)
          if (s.serverStatus case final status?) status.id: status.name,
      };
      return _CountTiles(
        empty: 'No servers yet.',
        counts: _countBy(servers.map((s) => s.serverStatus?.id ?? '')),
        label: (id) => names[id] ?? id,
        tone: serverStatusTone,
        onTap: (id) {
          ref.read(serverFilterProvider.notifier).showStatus(id);
          context.go('/servers');
        },
      );
    },
  );
}

class _ClientCounts extends ConsumerWidget {
  const _ClientCounts();

  @override
  Widget build(BuildContext context, WidgetRef ref) => _Block(
    title: 'Customers',
    value: ref.watch(allClientsProvider),
    onRetry: () => ref.invalidate(allClientsProvider),
    builder: (clients) => _CountTiles(
      empty: 'No customers yet.',
      counts: _countBy(clients.values.map((c) => c.clientStatus)),
      label: (status) => status,
      tone: clientStatusTone,
      onTap: (status) {
        ref.read(clientQueryProvider.notifier).showStatus(status);
        context.go('/customers');
      },
    ),
  );
}

/// Rows per status, most first.
List<(String, int)> _countBy(Iterable<String> statuses) {
  final counts = <String, int>{};
  for (final status in statuses) {
    counts[status] = (counts[status] ?? 0) + 1;
  }
  return [for (final e in counts.entries) (e.key, e.value)]
    ..sort((a, b) => b.$2.compareTo(a.$2));
}

/// A titled part of the dashboard with its own loading and error state.
class _Block<T> extends StatelessWidget {
  const _Block({
    required this.title,
    required this.value,
    required this.onRetry,
    required this.builder,
  });

  final String title;
  final AsyncValue<T> value;
  final VoidCallback onRetry;
  final Widget Function(T data) builder;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(title, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 12),
      value.when(
        loading: () => const LoadingState(),
        error: (e, _) => ErrorState(
          title: 'Could not load this',
          error: e,
          onRetry: onRetry,
        ),
        data: builder,
      ),
    ],
  );
}

class _CountTiles extends StatelessWidget {
  const _CountTiles({
    required this.empty,
    required this.counts,
    required this.label,
    required this.tone,
    required this.onTap,
  });

  final String empty;
  final List<(String, int)> counts;
  final String Function(String status) label;
  final StatusTone Function(String status) tone;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    if (counts.isEmpty) return Text(empty);
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 12.0;
        final perRow = (constraints.maxWidth / 200).floor().clamp(2, 5);
        final width = (constraints.maxWidth - gap * (perRow - 1)) / perRow;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final (status, count) in counts)
              SizedBox(
                width: width.floorToDouble(),
                child: Card(
                  child: InkWell(
                    onTap: () => onTap(status),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$count',
                            style: Theme.of(context).textTheme.headlineMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 8),
                          StatusBadge(
                            label: status.isEmpty ? 'No status' : label(status),
                            tone: tone(status),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _RecentActivity extends ConsumerWidget {
  const _RecentActivity();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clients = ref.watch(allClientsProvider);
    String clientName(String id) => clients.when(
      loading: () => 'Loading client...',
      error: (_, _) => 'Client name unavailable',
      data: (byId) => byId[id]?.name ?? 'Unknown client',
    );

    return _Block(
      title: 'Recent activity',
      value: ref.watch(recentActivityProvider),
      onRetry: () => ref.invalidate(recentActivityProvider),
      builder: (activities) {
        if (activities.isEmpty) {
          return const EmptyState(
            icon: Ph.clock,
            title: 'No activity recorded yet',
          );
        }
        final days = <String, List<ActivityRecord>>{};
        for (final activity in activities) {
          days.putIfAbsent(formatDay(activity.date), () => []).add(activity);
        }
        return Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final MapEntry(key: day, value: rows) in days.entries) ...[
                Container(
                  color: Theme.of(context).colorScheme.surfaceContainer,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  child: Text(
                    day,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ),
                for (final activity in rows)
                  ActivityTile(
                    activity: activity,
                    title: clientName(activity.entityId),
                    when: [
                      activity.operationLabel,
                      if (activity.date case final date?) formatTime(date),
                    ].join(' · '),
                    maxLines: 2,
                    onTap: activity.entityId.isEmpty
                        ? null
                        : () => context.go(
                            '/customers/${Uri.encodeComponent(activity.entityId)}'
                            '?tab=activity',
                          ),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}
