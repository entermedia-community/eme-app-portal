import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/open_link.dart';
import '../core/ph.dart';
import '../models/emeserver_record.dart';
import '../providers/portal_provider.dart';
import 'server_form_page.dart';

/// Lists the emeserver instances associated with the emeaiprofessional
/// table: those referencing an AiProfessional directly, or running on a
/// deployment host an AiProfessional record points at.
class ServersPage extends ConsumerWidget {
  const ServersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(portalDataProvider);

    return Scaffold(
      body: data.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => _ErrorState(
          message: '$e',
          onRetry: () => ref.invalidate(portalDataProvider),
        ),
        data: (portal) {
          final servers = portal.associatedServers;
          if (servers.isEmpty) {
            return const _EmptyState();
          }
          return RefreshIndicator(
            onRefresh: () async => ref.refresh(portalDataProvider.future),
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: servers.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, i) => _ServerCard(server: servers[i]),
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const ServerFormPage()),
        ),
        icon: const Icon(Ph.plus),
        label: const Text('New server'),
      ),
    );
  }
}

class _ServerCard extends StatelessWidget {
  const _ServerCard({required this.server});

  final EmeserverRecord server;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final subtitles = <String>[
      if (server.serverDescription.isNotEmpty) server.serverDescription,
      if (server.hostMachine != null) 'Host: ${server.hostMachine!.name}',
      if (server.aiProfessionals.isNotEmpty)
        'AiProfessional: ${server.aiProfessionals.map((p) => p.name).join(', ')}',
      if (server.memberCount > 0) '${server.memberCount} members',
      if (server.serverMediaDbUrl.isNotEmpty) server.serverMediaDbUrl,
    ];

    return Card(
      child: ListTile(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => ServerFormPage(server: server)),
        ),
        leading: CircleAvatar(
          backgroundColor: theme.colorScheme.secondaryContainer,
          child: Text(
            server.name.isEmpty ? '?' : server.name.substring(0, 1).toUpperCase(),
          ),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(server.name,
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w600)),
            ),
            if (server.serverStatus != null) ...[
              const SizedBox(width: 8),
              _StatusBadge(status: server.serverStatus!),
            ],
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final s in subtitles)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(s, style: theme.textTheme.bodySmall),
              ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: server.chatUrl.isEmpty
                  ? 'No base URL set'
                  : 'Open chat',
              onPressed: server.chatUrl.isEmpty
                  ? null
                  : () => openInNewTab(server.chatUrl),
              icon: const Icon(Ph.chatDots, size: 20),
            ),
            const Padding(
              padding: EdgeInsets.only(right: 8),
              child: Icon(Ph.pencilSimple, size: 20),
            ),
          ],
        ),
        isThreeLine: subtitles.length > 2,
      ),
    );
  }
}

/// Small colored pill showing a server's status (serverstatus list value).
class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final RecordRef status;

  static const Map<String, Color> _colors = {
    'requested': Colors.blue,
    'created': Colors.teal,
    'paying': Colors.green,
    'expired': Colors.orange,
    'deleted': Colors.red,
  };

  @override
  Widget build(BuildContext context) {
    final color = _colors[status.id] ?? Colors.grey;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
          Text(
            status.name.isEmpty ? status.id : status.name,
            style: TextStyle(color: color, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        const SizedBox(height: 96),
        Icon(Ph.database, size: 56, color: Theme.of(context).disabledColor),
        const SizedBox(height: 16),
        Center(
          child: Text(
            'No servers associated with an AiProfessional yet.',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: Text(
            'Create one with the button below.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Ph.warning, size: 48),
            const SizedBox(height: 12),
            Text('Could not load servers',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
