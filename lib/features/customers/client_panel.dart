import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/ph.dart';
import '../../models/activity_record.dart';
import '../../models/emeserver_record.dart';
import '../../models/newclient_record.dart';
import '../../providers/customers_provider.dart';
import '../../widgets/activity_tile.dart';
import '../../widgets/list_detail_layout.dart';
import '../../widgets/ref_picker.dart';
import '../../widgets/states.dart';
import '../../widgets/status_badge.dart';

/// One client: its details and its activity.
class ClientPanel extends ConsumerWidget {
  const ClientPanel({
    super.key,
    required this.clientId,
    this.showActivity = false,
  });

  final String clientId;
  final bool showActivity;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void close() => context.go('/customers');

    final search = ref.watch(clientSearchProvider);
    var client = search.value?.where((c) => c.id == clientId).firstOrNull;
    if (client == null) {
      // Not in the list: a link, or the search and filters exclude it.
      final loaded = ref.watch(clientProvider(clientId));
      client = loaded.value;
      if (client == null) {
        return Column(
          children: [
            DetailHeader(title: 'Client', onClose: close),
            const Divider(),
            Expanded(
              child: loaded.when(
                loading: () => const LoadingState(),
                error: (e, _) => ErrorState(
                  title: 'Could not load this client',
                  error: e,
                  onRetry: () => ref.invalidate(clientProvider(clientId)),
                ),
                data: (_) => const EmptyState(
                  icon: Ph.users,
                  title: 'This client does not exist',
                ),
              ),
            ),
          ],
        );
      }
    }

    return DefaultTabController(
      length: 2,
      initialIndex: showActivity ? 1 : 0,
      child: Column(
        children: [
          DetailHeader(
            title: client.name,
            onClose: close,
            badge: client.clientStatus.isEmpty
                ? null
                : StatusBadge(
                    label: client.clientStatus,
                    tone: clientStatusTone(client.clientStatus),
                  ),
          ),
          const TabBar(
            tabs: [
              Tab(text: 'Details'),
              Tab(text: 'Activity'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _DetailsTab(client: client),
                _ActivityTab(clientId: client.id),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailsTab extends ConsumerStatefulWidget {
  const _DetailsTab({required this.client});

  final NewClientRecord client;

  @override
  ConsumerState<_DetailsTab> createState() => _DetailsTabState();
}

class _DetailsTabState extends ConsumerState<_DetailsTab>
    with AutomaticKeepAliveClientMixin {
  late RecordRef? _professional = widget.client.aiProfessional;
  bool _saving = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void didUpdateWidget(_DetailsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Changed in the edit form.
    final professional = widget.client.aiProfessional;
    if (professional != oldWidget.client.aiProfessional) {
      _professional = professional;
    }
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    final professional = _professional;
    setState(() => _saving = true);
    try {
      await ref
          .read(customersDataProvider.notifier)
          .assignProfessional(widget.client.id, professional?.id);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            professional == null
                ? '${widget.client.name} is now unassigned'
                : '${widget.client.name} assigned to ${professional.name}',
          ),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Could not save: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final client = widget.client;
    final professionals = ref.watch(customersDataProvider);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () =>
                context.go('/customers/${Uri.encodeComponent(client.id)}/edit'),
            icon: const Icon(Ph.pencilSimple, size: 18),
            label: const Text('Edit'),
          ),
        ),
        const SizedBox(height: 20),
        professionals.when(
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => ErrorState(
            title: 'Could not load the AiProfessionals',
            error: e,
            onRetry: () => ref.invalidate(customersDataProvider),
          ),
          data: (data) => RefPicker(
            label: 'AiProfessional',
            noneLabel: 'Unassigned',
            options: data.professionals,
            selected: _professional,
            onChanged: (p) => setState(() => _professional = p),
          ),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: _saving || _professional == client.aiProfessional
                ? null
                : _save,
            icon: BusyIcon(Ph.floppyDisk, busy: _saving),
            label: const Text('Save'),
          ),
        ),
        const SizedBox(height: 24),
        DetailField(label: 'Email', value: client.email),
        DetailField(label: 'Phone', value: client.phoneNumber),
        DetailField(label: 'Owner', value: client.owner?.name ?? ''),
        DetailField(label: 'Note', value: client.note),
        DetailField(label: 'Source', value: client.sourcePath),
      ],
    );
  }
}

class _ActivityTab extends ConsumerWidget {
  const _ActivityTab({required this.clientId});

  final String clientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activities = ref.watch(clientActivityProvider(clientId));
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 16),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: _LogActivity(clientId: clientId),
        ),
        ...activities.when(
          loading: () => const [LoadingState()],
          error: (e, _) => [
            ErrorState(
              title: 'Could not load the activity',
              error: e,
              onRetry: () => ref.invalidate(clientActivityProvider(clientId)),
            ),
          ],
          data: (rows) => rows.isEmpty
              ? const [
                  EmptyState(icon: Ph.clock, title: 'No activity recorded yet'),
                ]
              : [
                  for (final activity in rows)
                    ActivityTile(
                      activity: activity,
                      title: activity.operationLabel,
                      when: formatDateTime(activity.date),
                    ),
                ],
        ),
      ],
    );
  }
}

/// Kinds of activity a user can log, stored as they are in `operation`.
const _operations = ['note', 'call', 'email', 'task', 'entitiesaved'];

/// A button that opens the form to add an activity.
class _LogActivity extends ConsumerStatefulWidget {
  const _LogActivity({required this.clientId});

  final String clientId;

  @override
  ConsumerState<_LogActivity> createState() => _LogActivityState();
}

class _LogActivityState extends ConsumerState<_LogActivity>
    with AutomaticKeepAliveClientMixin {
  final _details = TextEditingController();
  String _operation = _operations.first;
  bool _open = false;
  bool _saving = false;
  String? _error;

  // Keeps a half-written note while the other tab is open.
  @override
  bool get wantKeepAlive => _open;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  void _setOpen(bool open) {
    setState(() => _open = open);
    updateKeepAlive();
  }

  Future<void> _submit() async {
    final details = _details.text.trim();
    if (details.isEmpty) {
      setState(() => _error = 'Write what happened before saving.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(clientActivityProvider(widget.clientId).notifier)
          .addActivity(operation: _operation, details: details);
      if (!mounted) return;
      _details.clear();
      _setOpen(false);
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not save: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (!_open) {
      return Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          onPressed: () => _setOpen(true),
          icon: const Icon(Ph.plus, size: 18),
          label: const Text('Log activity'),
        ),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _operation,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Type'),
              items: [
                for (final op in _operations)
                  DropdownMenuItem(
                    value: op,
                    child: Text(ActivityRecord.labelFor(op)),
                  ),
              ],
              onChanged: (op) =>
                  setState(() => _operation = op ?? _operations.first),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _details,
              autofocus: true,
              minLines: 3,
              maxLines: 6,
              decoration: InputDecoration(
                labelText: 'What happened?',
                alignLabelWithHint: true,
                errorText: _error,
                errorMaxLines: 3,
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            const SizedBox(height: 12),
            OverflowBar(
              alignment: MainAxisAlignment.end,
              spacing: 8,
              overflowSpacing: 8,
              children: [
                TextButton(
                  onPressed: _saving ? null : () => _setOpen(false),
                  child: const Text('Cancel'),
                ),
                FilledButton.icon(
                  onPressed: _saving ? null : _submit,
                  icon: BusyIcon(Ph.floppyDisk, busy: _saving),
                  label: const Text('Save activity'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
