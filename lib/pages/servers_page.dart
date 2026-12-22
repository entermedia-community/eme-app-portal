import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/open_link.dart';
import '../core/ph.dart';
import '../models/emeapp_record.dart';
import '../models/emeserver_record.dart';
import '../providers/portal_provider.dart';
import 'app_form_page.dart';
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

class _ServerCard extends ConsumerWidget {
  const _ServerCard({required this.server});

  final EmeserverRecord server;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final subtitles = <String>[
      if (server.serverDescription.isNotEmpty) server.serverDescription,
      if (server.hostMachine != null) 'Host: ${server.hostMachine!.name}',
      if (server.aiProfessionals.isNotEmpty)
        'AiProfessional: ${server.aiProfessionals.map((p) => p.name).join(', ')}',
      if (server.memberCount > 0) '${server.memberCount} members',
      if (server.serverMediaDbUrl.isNotEmpty) server.serverMediaDbUrl,
    ];

    final portal = ref.watch(portalDataProvider).value;
    final apps = portal?.appsForServer(server) ?? const <EmeappRecord>[];
    final deploy = ref.watch(deployProvider(server.id));

    return Card(
      child: Column(
        children: [
          ListTile(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => ServerFormPage(server: server)),
            ),
            leading: CircleAvatar(
              backgroundColor: theme.colorScheme.secondaryContainer,
              child: Text(
                server.name.isEmpty
                    ? '?'
                    : server.name.substring(0, 1).toUpperCase(),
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
                  tooltip: deploy.running
                      ? 'Deploying...'
                      : 'Deploy this server',
                  onPressed: deploy.running
                      ? null
                      : () =>
                            ref.read(deployProvider(server.id).notifier).deploy(server),
                  icon: deploy.running
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Ph.rocketLaunch, size: 20),
                ),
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
          for (final app in apps) _AppRow(app: app, server: server),
          _AddAppRow(server: server),
          _DeployStatus(server: server, state: deploy),
        ],
      ),
    );
  }
}

/// Shows the outcome of the last deploy run for [server]: the in-flight
/// spinner while the scenario runs, then the scenario's response or the
/// error, with a button to run it again.
class _DeployStatus extends ConsumerWidget {
  const _DeployStatus({required this.server, required this.state});

  final EmeserverRecord server;
  final DeployState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    if (!state.running && state.result == null && state.error == null) {
      return const SizedBox.shrink();
    }

    final ok = state.result?.succeeded ?? false;
    final color = state.error != null
        ? theme.colorScheme.error
        : ok
        ? Colors.green
        : theme.colorScheme.primary;
    final icon = state.error != null
        ? Ph.warningCircle
        : ok
        ? Ph.checkCircle
        : Ph.rocketLaunch;
    final text = state.error ?? state.result?.message ?? '';

    return Padding(
      padding: const EdgeInsets.only(left: 16, right: 8, bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  state.running ? 'Deploying ${server.name}...' : text,
                  style: theme.textTheme.bodySmall?.copyWith(color: color),
                ),
                if (!state.running)
                  TextButton(
                    onPressed: () => ref
                        .read(deployProvider(server.id).notifier)
                        .deploy(server),
                    child: const Text('Deploy again'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One connected emeapp: a link to the app on this server (base URL plus
/// `/site/<slug>`, opened in a new tab) with a pencil to edit the record.
class _AppRow extends StatelessWidget {
  const _AppRow({required this.app, required this.server});

  final EmeappRecord app;
  final EmeserverRecord server;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final url = app.urlFor(server.baseUrl);

    return InkWell(
      onTap: url.isEmpty ? null : () => openInNewTab(url),
      child: Padding(
        padding: const EdgeInsets.only(left: 16, right: 4),
        child: Row(
          children: [
            Icon(Ph.appWindow,
                size: 18, color: theme.colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '${app.name}  ${app.path}',
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: url.isEmpty ? null : theme.colorScheme.primary,
                  decoration: url.isEmpty ? null : TextDecoration.underline,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Edit app',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => AppFormPage(app: app)),
              ),
              icon: const Icon(Ph.pencilSimple, size: 18),
            ),
          ],
        ),
      ),
    );
  }
}

/// Plus button that opens the app form with this server pre-selected.
class _AddAppRow extends StatelessWidget {
  const _AddAppRow({required this.server});

  final EmeserverRecord server;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AppFormPage(initialServer: server),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.only(left: 16, right: 4, top: 4, bottom: 8),
        child: Row(
          children: [
            Icon(Ph.plus, size: 18, color: Theme.of(context).disabledColor),
            const SizedBox(width: 12),
            Text('Add app',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).disabledColor,
                    )),
          ],
        ),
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
