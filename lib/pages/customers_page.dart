import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/ph.dart';
import '../models/emeserver_record.dart';
import '../models/newclient_record.dart';
import '../providers/customers_provider.dart';
import 'client_detail_dialog.dart';

/// Lists the emnewclient leads. The search box runs a server-side search
/// through the mediadb search REST API (name / email / note), with an
/// AiProfessional filter and a sort dropdown (name or status). Tapping a
/// client opens the large detail dialog with its Details, Activity and
/// Add Activity tabs.
class CustomersPage extends ConsumerStatefulWidget {
  const CustomersPage({super.key});

  @override
  ConsumerState<CustomersPage> createState() => _CustomersPageState();
}

class _CustomersPageState extends ConsumerState<CustomersPage> {
  final _searchController = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      ref.read(clientQueryProvider.notifier).setText(value);
    });
  }

  Future<void> _refresh() async {
    ref.invalidate(customersDataProvider);
    final clients = await ref.refresh(clientSearchProvider.future);
    // Pulling the refreshed list keeps the spinner honest during refresh.
    if (clients.isEmpty) return;
  }

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(clientQueryProvider);
    final clientsAsync = ref.watch(clientSearchProvider);
    final professionalsAsync = ref.watch(customersDataProvider);

    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search clients',
                    prefixIcon: const Icon(Ph.magnifyingGlass),
                    isDense: true,
                    border: const OutlineInputBorder(),
                    suffixIcon: query.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Ph.x),
                            onPressed: () {
                              _searchController.clear();
                              _onSearchChanged('');
                            },
                          ),
                  ),
                  onChanged: _onSearchChanged,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: professionalsAsync.when(
                        loading: () => const SizedBox.shrink(),
                        error: (_, _) => const SizedBox.shrink(),
                        data: (customers) => _ProfessionalFilter(
                          value: query.professionalId,
                          professionals: customers.professionals,
                          onChanged: (id) => ref
                              .read(clientQueryProvider.notifier)
                              .setProfessional(id),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _SortFilter(
                      value: query.sort,
                      onChanged: (sort) => ref
                          .read(clientQueryProvider.notifier)
                          .setSort(sort),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: clientsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => _ErrorState(
                message: '$e',
                onRetry: () => ref.invalidate(clientSearchProvider),
              ),
              data: (clients) => clients.isEmpty
                  ? const _EmptyState()
                  : RefreshIndicator(
                      onRefresh: _refresh,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: clients.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: 12),
                        itemBuilder: (context, i) =>
                            _ClientCard(client: clients[i]),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dropdown that picks the AiProfessional filter ("All professionals"
/// included). Holds the professional record id.
class _ProfessionalFilter extends StatelessWidget {
  const _ProfessionalFilter({
    required this.value,
    required this.professionals,
    required this.onChanged,
  });

  final String? value;
  final List<RecordRef> professionals;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButton<String?>(
      value: professionals.any((p) => p.id == value) ? value : null,
      hint: const Text('All AiProfessionals'),
      isExpanded: true,
      underline: const SizedBox.shrink(),
      items: [
        const DropdownMenuItem<String?>(
          value: null,
          child: Text('All AiProfessionals'),
        ),
        ...professionals.map(
          (p) => DropdownMenuItem<String?>(value: p.id, child: Text(p.name)),
        ),
      ],
      onChanged: onChanged,
    );
  }
}

/// Dropdown that controls how the client list is sorted.
class _SortFilter extends StatelessWidget {
  const _SortFilter({required this.value, required this.onChanged});

  final CustomerSort value;
  final ValueChanged<CustomerSort> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButton<CustomerSort>(
      value: value,
      underline: const SizedBox.shrink(),
      items: [
        for (final sort in CustomerSort.values)
          DropdownMenuItem<CustomerSort>(
            value: sort,
            child: Row(
              children: [
                const Icon(Ph.arrowsLeftRight, size: 16),
                const SizedBox(width: 6),
                Text(sort.label),
              ],
            ),
          ),
      ],
      onChanged: (sort) => sort == null ? null : onChanged(sort),
    );
  }
}

class _ClientCard extends ConsumerWidget {
  const _ClientCard({required this.client});

  final NewClientRecord client;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final subtitles = <String>[
      if (client.note.isNotEmpty) client.note,
      if (client.clientStatus.isNotEmpty) 'Status: ${client.clientStatus}',
      if (client.owner != null && client.owner!.name.isNotEmpty)
        'Owner: ${client.owner!.name}',
      if (client.sourcePath.isNotEmpty) client.sourcePath,
    ];

    return Card(
      child: ListTile(
        onTap: () => showClientDetailDialog(context, ref, client),
        leading: CircleAvatar(
          backgroundColor: theme.colorScheme.secondaryContainer,
          child: Text(
            client.name.isEmpty ? '?' : client.name.substring(0, 1).toUpperCase(),
          ),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(client.name,
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w600)),
            ),
            if (client.aiProfessional != null) ...[
              const SizedBox(width: 8),
              _ProfessionalBadge(professional: client.aiProfessional!),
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
        trailing: const Icon(Ph.userCircle),
      ),
    );
  }
}

class _ProfessionalBadge extends StatelessWidget {
  const _ProfessionalBadge({required this.professional});

  final RecordRef professional;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: theme.colorScheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        professional.name,
        style: theme.textTheme.labelSmall
            ?.copyWith(color: theme.colorScheme.onTertiaryContainer),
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
        Icon(Ph.users, size: 56, color: Theme.of(context).disabledColor),
        const SizedBox(height: 16),
        Center(
          child: Text(
            'No clients match this search.',
            style: Theme.of(context).textTheme.bodyLarge,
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
            Text('Could not load clients',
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
