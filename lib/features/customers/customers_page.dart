import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ph.dart';
import '../../models/newclient_record.dart';
import '../../providers/customers_provider.dart';
import '../../widgets/app_table.dart';
import '../../widgets/list_detail_layout.dart';
import '../../widgets/list_tools.dart';
import '../../widgets/page_header.dart';
import '../../widgets/states.dart';
import '../../widgets/status_badge.dart';
import 'client_panel.dart';

/// The clients, with the one in the address (`/customers/<id>`) opened.
class CustomersPage extends ConsumerWidget {
  const CustomersPage({super.key, this.selectedId, this.showActivity = false});

  final String? selectedId;

  /// Opens the client on its Activity tab.
  final bool showActivity;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = selectedId;
    return ListDetailLayout(
      list: _ClientList(selectedId: id),
      detail: id == null
          ? null
          : ClientPanel(
              key: ValueKey(id),
              clientId: id,
              showActivity: showActivity,
            ),
    );
  }
}

class _ClientList extends ConsumerWidget {
  const _ClientList({required this.selectedId});

  final String? selectedId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = ref.watch(clientQueryProvider);
    final notifier = ref.read(clientQueryProvider.notifier);
    final search = ref.watch(clientSearchProvider);
    final professionals =
        ref.watch(customersDataProvider).value?.professionals ?? const [];
    final statuses = {
      for (final client in search.value ?? const <NewClientRecord>[])
        client.clientStatus,
    }.toList()..sort();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Contacts',
          onRefresh: () {
            ref.invalidate(customersDataProvider);
            ref.invalidate(clientSearchProvider);
          },
          actions: [
            // The table is sorted by its headers.
            if (!isWideLayout(context))
              PopupMenuButton<CustomerSort>(
                tooltip: 'Sort',
                icon: const Icon(Ph.sortAscending, size: 20),
                initialValue: query.sort,
                onSelected: notifier.setSort,
                itemBuilder: (_) => [
                  for (final sort in CustomerSort.values)
                    PopupMenuItem(value: sort, child: Text(sort.label)),
                ],
              ),
            if (MediaQuery.sizeOf(context).width < 480)
              IconButton.filled(
                onPressed: () => context.go('/customers/new'),
                icon: const Icon(Ph.plus, size: 20),
                tooltip: 'New contact',
              )
            else
              FilledButton.icon(
                onPressed: () => context.go('/customers/new'),
                icon: const Icon(Ph.plus, size: 18),
                label: const Text('New contact'),
              ),
          ],
        ),
        ListToolbar(
          search: SearchField(
            key: ValueKey(notifier.searchGeneration),
            hint: 'Search name, email or note',
            initialText: query.text,
            onChanged: notifier.setText,
          ),
          filters: [
            FilterDropdown(
              label: 'Status',
              value: query.status,
              options: {
                for (final s in statuses) s: s.isEmpty ? 'No status' : s,
              },
              onChanged: notifier.setStatus,
            ),
            FilterDropdown(
              label: 'AiProfessional',
              value: query.professionalId,
              options: {for (final p in professionals) p.id: p.name},
              onChanged: notifier.setProfessional,
            ),
          ],
        ),
        Expanded(
          child: search.when(
            // Keep the rows while a new search runs.
            skipLoadingOnReload: true,
            loading: () => const LoadingState(),
            error: (e, _) => ErrorState(
              title: 'Could not load clients',
              error: e,
              onRetry: () => ref.invalidate(clientSearchProvider),
            ),
            data: (found) {
              final clients = found.where(query.matches).toList();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ResultCount(
                    text: clients.length == 1
                        ? '1 client'
                        : '${clients.length} clients',
                    loading: search.isLoading,
                  ),
                  Expanded(
                    child: clients.isEmpty
                        ? const EmptyState(
                            icon: Ph.users,
                            title: 'No clients found',
                            message: 'Try another search or clear the filters.',
                          )
                        : _rows(context, clients, query, notifier),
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
    List<NewClientRecord> clients,
    ClientQuery query,
    ClientQueryNotifier notifier,
  ) {
    void open(NewClientRecord client) =>
        context.go('/customers/${Uri.encodeComponent(client.id)}');

    if (!isWideLayout(context)) {
      return ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        itemCount: clients.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (_, i) =>
            _ClientCard(client: clients[i], onTap: () => open(clients[i])),
      );
    }

    void toggle(CustomerSort up, CustomerSort down) =>
        notifier.setSort(query.sort == up ? down : up);
    bool? direction(CustomerSort up, CustomerSort down) => query.sort == up
        ? true
        : query.sort == down
        ? false
        : null;

    return AppTable<NewClientRecord>(
      rows: clients,
      isSelected: (c) => c.id == selectedId,
      onTap: open,
      columns: [
        AppColumn(
          label: 'Name',
          flex: 3,
          ascending: direction(CustomerSort.nameAsc, CustomerSort.nameDesc),
          onSort: () => toggle(CustomerSort.nameAsc, CustomerSort.nameDesc),
          cell: (c) => TextCell(c.name, strong: true),
        ),
        AppColumn(
          label: 'Status',
          ascending: direction(CustomerSort.statusAsc, CustomerSort.statusDesc),
          onSort: () => toggle(CustomerSort.statusAsc, CustomerSort.statusDesc),
          cell: (c) => c.clientStatus.isEmpty
              ? const TextCell('')
              : StatusBadge(
                  label: c.clientStatus,
                  tone: clientStatusTone(c.clientStatus),
                ),
        ),
        AppColumn(
          label: 'AiProfessional',
          cell: (c) => TextCell(c.aiProfessional?.name ?? ''),
        ),
        AppColumn(
          label: 'Email',
          flex: 3,
          minTableWidth: 720,
          cell: (c) => TextCell(c.email),
        ),
        AppColumn(
          label: 'Phone',
          minTableWidth: 860,
          cell: (c) => TextCell(c.phoneNumber),
        ),
      ],
    );
  }
}

class _ClientCard extends StatelessWidget {
  const _ClientCard({required this.client, required this.onTap});

  final NewClientRecord client;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final summary = [
      client.aiProfessional?.name ?? '',
      client.email,
    ].where((s) => s.isNotEmpty).join(' · ');
    return Card(
      child: ListTile(
        onTap: onTap,
        title: Text(
          client.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: summary.isEmpty
            ? null
            : Text(summary, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: client.clientStatus.isEmpty
            ? null
            : StatusBadge(
                label: client.clientStatus,
                tone: clientStatusTone(client.clientStatus),
              ),
      ),
    );
  }
}
