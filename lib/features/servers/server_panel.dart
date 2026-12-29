import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../config.dart';
import '../../core/open_link.dart';
import '../../core/ph.dart';
import '../../models/emeapp_record.dart';
import '../../models/emeserver_record.dart';
import '../../providers/portal_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/list_detail_layout.dart';
import '../../widgets/states.dart';
import 'servers_page.dart' show ServerStatusBadge;

/// One server: what can be done with it, its apps and its details.
class ServerPanel extends ConsumerWidget {
  const ServerPanel({super.key, required this.serverId});

  final String serverId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void close() => context.go('/servers');
    final data = ref.watch(portalDataProvider);

    Widget message(Widget child) => Column(
      children: [
        DetailHeader(title: 'Server', onClose: close),
        const Divider(),
        Expanded(child: child),
      ],
    );

    return data.when(
      loading: () => message(const LoadingState()),
      error: (e, _) => message(
        ErrorState(
          title: 'Could not load this server',
          error: e,
          onRetry: () => ref.invalidate(portalDataProvider),
        ),
      ),
      data: (portal) {
        final server = portal.serverById(serverId);
        if (server == null) {
          return message(
            // A new server is not in the old rows yet.
            data.isLoading
                ? const LoadingState()
                : const EmptyState(
                    icon: Ph.database,
                    title: 'This server does not exist',
                  ),
          );
        }
        return Column(
          children: [
            DetailHeader(
              title: server.name,
              onClose: close,
              badge: server.serverStatus == null
                  ? null
                  : ServerStatusBadge(status: server.serverStatus),
            ),
            const Divider(),
            Expanded(
              child: _ServerDetails(
                server: server,
                apps: portal.appsForServer(server),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ServerDetails extends ConsumerWidget {
  const _ServerDetails({required this.server, required this.apps});

  final EmeserverRecord server;
  final List<EmeappRecord> apps;

  String get _path => '/servers/${Uri.encodeComponent(server.id)}';

  Future<void> _deploy(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Deploy ${server.name}?'),
        content: Text(
          'This runs the deploy scenario on $deployServer. It can take several '
          'minutes.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Deploy'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await ref.read(deployProvider(server.id).notifier).deploy(server);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final deploy = ref.watch(deployProvider(server.id));

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: deploy.running ? null : () => _deploy(context, ref),
              icon: BusyIcon(Ph.rocketLaunch, busy: deploy.running),
              label: Text(deploy.running ? 'Deploying...' : 'Deploy'),
            ),
            OutlinedButton.icon(
              onPressed: () => context.go('$_path/edit'),
              icon: const Icon(Ph.pencilSimple, size: 18),
              label: const Text('Edit'),
            ),
            Tooltip(
              message: server.chatUrl.isEmpty ? 'No base URL set' : '',
              child: OutlinedButton.icon(
                onPressed: server.chatUrl.isEmpty
                    ? null
                    : () => openInNewTab(server.chatUrl),
                icon: const Icon(Ph.chatDots, size: 18),
                label: const Text('Open chat'),
              ),
            ),
          ],
        ),
        _DeployOutcome(state: deploy),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(child: Text('Apps', style: theme.textTheme.titleMedium)),
            TextButton.icon(
              onPressed: () => context.go('$_path/apps/new'),
              icon: const Icon(Ph.plus, size: 18),
              label: const Text('Add app'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (apps.isEmpty)
          Text(
            'No apps on this server yet.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          )
        else
          Card(
            child: Column(
              children: [
                for (final (i, app) in apps.indexed) ...[
                  if (i > 0) const Divider(),
                  _AppTile(
                    app: app,
                    url: app.urlFor(server.baseUrl),
                    onEdit: () => context.go(
                      '$_path/apps/${Uri.encodeComponent(app.id)}/edit',
                    ),
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: 24),
        DetailField(label: 'Subtitle', value: server.subtitle),
        DetailField(label: 'Description', value: server.serverDescription),
        DetailField(
          label: 'AiProfessionals',
          value: server.aiProfessionals.map((p) => p.name).join(', '),
        ),
        DetailField(label: 'Host', value: server.hostMachine?.name ?? ''),
        DetailField(label: 'Base URL', value: server.baseUrl),
        DetailField(label: 'MediaDB URL', value: server.serverMediaDbUrl),
        DetailField(label: 'Members', value: '${server.memberCount}'),
      ],
    );
  }
}

/// An app on the server; opens in a new tab when the server has a base URL.
class _AppTile extends StatelessWidget {
  const _AppTile({required this.app, required this.url, required this.onEdit});

  final EmeappRecord app;
  final String url;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: const Icon(Ph.appWindow, size: 20),
    title: Text(app.name, maxLines: 1, overflow: TextOverflow.ellipsis),
    subtitle: Text(app.path, maxLines: 1, overflow: TextOverflow.ellipsis),
    onTap: url.isEmpty ? null : () => openInNewTab(url),
    trailing: IconButton(
      icon: const Icon(Ph.pencilSimple, size: 18),
      tooltip: 'Edit ${app.name}',
      onPressed: onEdit,
    ),
  );
}

/// What the last deploy answered.
class _DeployOutcome extends StatelessWidget {
  const _DeployOutcome({required this.state});

  final DeployState state;

  @override
  Widget build(BuildContext context) {
    final text = state.error ?? state.result?.message;
    if (state.running || text == null) return const SizedBox.shrink();
    final tone = state.error == null && state.result!.succeeded
        ? StatusTone.positive
        : StatusTone.danger;
    final colors = StatusColors.of(context);
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.background(tone),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            tone == StatusTone.positive ? Ph.checkCircle : Ph.warningCircle,
            size: 20,
            color: colors.text(tone),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SelectableText(
              text,
              style: TextStyle(color: colors.text(tone)),
            ),
          ),
        ],
      ),
    );
  }
}
