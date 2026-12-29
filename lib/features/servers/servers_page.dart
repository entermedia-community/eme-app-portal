import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ph.dart';
import '../../models/emeserver_record.dart';
import '../../providers/portal_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_table.dart';
import '../../widgets/list_detail_layout.dart';
import '../../widgets/list_tools.dart';
import '../../widgets/page_header.dart';
import '../../widgets/states.dart';
import '../../widgets/status_badge.dart';
import 'server_panel.dart';

/// The servers associated with an AiProfessional (directly, or through their
/// deployment host), with the one in the address (`/servers/<id>`) opened.
class ServersPage extends ConsumerWidget {
  const ServersPage({super.key, this.selectedId});

  final String? selectedId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = selectedId;
    return ListDetailLayout(
      list: _ServerList(selectedId: id),
      detail: id == null ? null : ServerPanel(key: ValueKey(id), serverId: id),
    );
  }
}

class _ServerList extends ConsumerWidget {
  const _ServerList({required this.selectedId});

  final String? selectedId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(portalDataProvider);
    final filter = ref.watch(serverFilterProvider);
    final notifier = ref.read(serverFilterProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Servers',
          onRefresh: () => ref.invalidate(portalDataProvider),
          actions: [
            FilledButton.icon(
              onPressed: () => context.go('/servers/new'),
              icon: const Icon(Ph.plus, size: 18),
              label: const Text('New server'),
            ),
          ],
        ),
        Expanded(
          child: data.when(
            loading: () => const LoadingState(),
            error: (e, _) => ErrorState(
              title: 'Could not load servers',
              error: e,
              onRetry: () => ref.invalidate(portalDataProvider),
            ),
            data: (portal) {
              final all = portal.associatedServers;
              if (all.isEmpty) {
                return const EmptyState(
                  icon: Ph.database,
                  title: 'No servers yet',
                  message:
                      'Servers appear here once they are linked to an '
                      'AiProfessional.',
                );
              }
              final servers = all.where(filter.matches).toList();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ListToolbar(
                    search: SearchField(
                      key: ValueKey(notifier.searchGeneration),
                      hint: 'Search name, host or AiProfessional',
                      initialText: filter.text,
                      onChanged: notifier.setText,
                    ),
                    filters: [
                      FilterDropdown(
                        label: 'Status',
                        value: filter.statusId,
                        options: {
                          for (final s in portal.serverStatuses) s.id: s.name,
                          if (all.any((s) => s.serverStatus == null))
                            '': 'No status',
                        },
                        onChanged: notifier.setStatus,
                      ),
                    ],
                  ),
                  ResultCount(
                    text: servers.length == 1
                        ? '1 server'
                        : '${servers.length} servers',
                    loading: data.isLoading,
                  ),
                  Expanded(
                    child: servers.isEmpty
                        ? const EmptyState(
                            icon: Ph.database,
                            title: 'No servers found',
                            message: 'Try another search or clear the filter.',
                          )
                        : _rows(context, portal, servers),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _rows(
    BuildContext context,
    PortalData portal,
    List<EmeserverRecord> servers,
  ) {
    void open(EmeserverRecord server) =>
        context.go('/servers/${Uri.encodeComponent(server.id)}');

    if (!isWideLayout(context)) {
      return ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        itemCount: servers.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (_, i) =>
            _ServerCard(server: servers[i], onTap: () => open(servers[i])),
      );
    }

    return AppTable<EmeserverRecord>(
      rows: servers,
      isSelected: (s) => s.id == selectedId,
      onTap: open,
      columns: [
        AppColumn(
          label: 'Name',
          flex: 3,
          cell: (s) => Row(
            children: [
              Flexible(child: TextCell(s.name, strong: true)),
              DeployIndicator(serverId: s.id),
            ],
          ),
        ),
        AppColumn(
          label: 'Status',
          cell: (s) => ServerStatusBadge(status: s.serverStatus),
        ),
        AppColumn(
          label: 'AiProfessional',
          cell: (s) => TextCell(s.aiProfessionals.map((p) => p.name).join(', ')),
        ),
        AppColumn(
          label: 'Host',
          minTableWidth: 640,
          cell: (s) => TextCell(s.hostMachine?.name ?? ''),
        ),
        AppColumn(
          label: 'Members',
          flex: 1,
          minTableWidth: 760,
          cell: (s) => TextCell('${s.memberCount}'),
        ),
        AppColumn(
          label: 'Apps',
          flex: 1,
          minTableWidth: 760,
          cell: (s) => TextCell('${portal.appsForServer(s).length}'),
        ),
      ],
    );
  }
}

class _ServerCard extends StatelessWidget {
  const _ServerCard({required this.server, required this.onTap});

  final EmeserverRecord server;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final summary = [
      server.hostMachine?.name ?? '',
      for (final p in server.aiProfessionals) p.name,
    ].where((s) => s.isNotEmpty).join(' · ');
    return Card(
      child: ListTile(
        onTap: onTap,
        title: Row(
          children: [
            Flexible(
              child: Text(
                server.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            DeployIndicator(serverId: server.id),
          ],
        ),
        subtitle: summary.isEmpty
            ? null
            : Text(summary, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: server.serverStatus == null
            ? null
            : ServerStatusBadge(status: server.serverStatus),
      ),
    );
  }
}

class ServerStatusBadge extends StatelessWidget {
  const ServerStatusBadge({super.key, required this.status});

  final RecordRef? status;

  @override
  Widget build(BuildContext context) {
    final status = this.status;
    if (status == null) return const TextCell('');
    return StatusBadge(
      label: status.name.isEmpty ? status.id : status.name,
      tone: serverStatusTone(status.id),
    );
  }
}

/// Marks a server that is being deployed, or was since the app opened.
class DeployIndicator extends ConsumerWidget {
  const DeployIndicator({super.key, required this.serverId});

  final String serverId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(deployProvider(serverId));
    if (!state.running && state.result == null && state.error == null) {
      return const SizedBox.shrink();
    }
    final colors = StatusColors.of(context);
    final ok = state.result?.succeeded ?? false;
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: state.running
          ? const Tooltip(
              message: 'Deploying',
              child: BusyIcon(Ph.rocketLaunch, busy: true),
            )
          : Tooltip(
              message: ok ? 'Deployed' : 'Deploy failed',
              child: Icon(
                ok ? Ph.checkCircle : Ph.warningCircle,
                size: 18,
                color: colors.text(
                  ok ? StatusTone.positive : StatusTone.danger,
                ),
              ),
            ),
    );
  }
}
