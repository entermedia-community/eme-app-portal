import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/ph.dart';
import '../models/activity_record.dart';
import '../models/emeserver_record.dart';
import '../models/newclient_record.dart';
import '../providers/customers_provider.dart';

/// Operations offered on the Add Activity tab. Stored verbatim in the
/// entityactivityhistory operation field.
const _activityOperations = <String>[
  'note',
  'call',
  'email',
  'task',
  'entitiesaved',
];

/// Shows the large per-client dialog with the Details, Activity and
/// Add Activity tabs. [initialTab] picks the starting tab: 0 Details,
/// 1 Activity, 2 Add Activity.
Future<void> showClientDetailDialog(
  BuildContext context,
  WidgetRef ref,
  NewClientRecord client, {
  int initialTab = 0,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => Dialog.fullscreen(
      child: ClientDetailDialog(client: client, initialTab: initialTab),
    ),
  );
}

/// The client detail dialog: a header with the client name and status,
/// then top tabs for the details panel (open by default), the client's
/// activity list and a form to add more activity.
class ClientDetailDialog extends ConsumerStatefulWidget {
  const ClientDetailDialog({
    required this.client,
    this.initialTab = 0,
    super.key,
  });

  final NewClientRecord client;

  /// The tab the dialog opens on: 0 Details, 1 Activity, 2 Add Activity.
  final int initialTab;

  @override
  ConsumerState<ClientDetailDialog> createState() => _ClientDetailDialogState();
}

class _ClientDetailDialogState extends ConsumerState<ClientDetailDialog>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(
    length: 3,
    vsync: this,
    initialIndex: widget.initialTab.clamp(0, 2),
  );

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final client = widget.client;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Flexible(
              child: Text(
                client.name,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleLarge,
              ),
            ),
            if (client.clientStatus.isNotEmpty) ...[
              const SizedBox(width: 12),
              _StatusChip(status: client.clientStatus),
            ],
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Ph.x),
            tooltip: 'Close',
            onPressed: () => Navigator.of(context).pop(),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Material(
            color: theme.colorScheme.surface,
            child: TabBar(
              controller: _tabs,
              tabs: const [
                Tab(icon: Icon(Ph.info), text: 'Details'),
                Tab(icon: Icon(Ph.clockCounterClockwise), text: 'Activity'),
                Tab(icon: Icon(Ph.plus), text: 'Add Activity'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                _DetailsTab(client: client),
                _ActivityTab(clientId: client.id),
                _AddActivityTab(client: client),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Colored pill showing the client status (Active / Old / No activity).
class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (background, foreground) = switch (status) {
      'Active' => (
          theme.colorScheme.primaryContainer,
          theme.colorScheme.onPrimaryContainer,
        ),
      'Old' => (
          theme.colorScheme.surfaceContainerHighest,
          theme.colorScheme.onSurfaceVariant,
        ),
      _ => (
          theme.colorScheme.errorContainer,
          theme.colorScheme.onErrorContainer,
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        status,
        style: theme.textTheme.labelMedium
            ?.copyWith(color: foreground, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// ---------------------------------------------------------------------
/// Details tab
/// ---------------------------------------------------------------------

class _DetailsTab extends ConsumerStatefulWidget {
  const _DetailsTab({required this.client});

  final NewClientRecord client;

  @override
  ConsumerState<_DetailsTab> createState() => _DetailsTabState();
}

class _DetailsTabState extends ConsumerState<_DetailsTab> {
  RecordRef? _selectedProfessional;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedProfessional = widget.client.aiProfessional;
  }

  @override
  void didUpdateWidget(covariant _DetailsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.client.id != widget.client.id) {
      _selectedProfessional = widget.client.aiProfessional;
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref
          .read(customersDataProvider.notifier)
          .assignProfessional(widget.client.id, _selectedProfessional?.id);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final client = widget.client;
    final professionalsAsync = ref.watch(customersDataProvider);

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        _InfoGrid(client: client),
        const SizedBox(height: 24),
        Text('AiProfessional', style: theme.textTheme.labelLarge),
        const SizedBox(height: 8),
        professionalsAsync.when(
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => Text('Could not load professionals: $e'),
          data: (data) => DropdownButtonFormField<RecordRef?>(
            initialValue: _selectedProfessional,
            isExpanded: true,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            ),
            hint: const Text('Unassigned'),
            items: [
              const DropdownMenuItem<RecordRef?>(
                value: null,
                child: Text('Unassigned'),
              ),
              // Keep the currently assigned professional in the list even
              // if the picklist no longer contains it.
              if (_selectedProfessional != null &&
                  !data.professionals.any(
                    (p) => p.id == _selectedProfessional!.id,
                  ))
                DropdownMenuItem<RecordRef?>(
                  value: _selectedProfessional,
                  child: Text(_selectedProfessional!.name),
                ),
              ...data.professionals.map(
                (p) => DropdownMenuItem<RecordRef?>(value: p, child: Text(p.name)),
              ),
            ],
            onChanged: (p) => setState(() => _selectedProfessional = p),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save'),
            ),
            const SizedBox(width: 12),
            TextButton.icon(
              icon: const Icon(Ph.clockCounterClockwise),
              label: const Text('Activity'),
              onPressed: () {
                // Switch the dialog to the Activity tab.
                final state = context
                    .findAncestorStateOfType<_ClientDetailDialogState>();
                state?._tabs.animateTo(1);
              },
            ),
          ],
        ),
      ],
    );
  }
}

/// One row of the details grid: label over value.
class _InfoField extends StatelessWidget {
  const _InfoField({required this.label, required this.value, this.icon});

  final String label;
  final String value;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 14, color: theme.colorScheme.outline),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: theme.textTheme.labelMedium
                    ?.copyWith(color: theme.colorScheme.outline),
              ),
            ],
          ),
          const SizedBox(height: 2),
          SelectableText(
            value.isEmpty ? '—' : value,
            style: theme.textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

/// The client's own fields, in a two column grid that collapses to one
/// column on narrow screens.
class _InfoGrid extends StatelessWidget {
  const _InfoGrid({required this.client});

  final NewClientRecord client;

  @override
  Widget build(BuildContext context) {
    final fields = <Widget>[
      _InfoField(label: 'Name', value: client.name, icon: Ph.user),
      _InfoField(
        label: 'Status',
        value: client.clientStatus,
        icon: Ph.sealCheck,
      ),
      _InfoField(
        label: 'Email',
        value: client.email,
        icon: Ph.envelope,
      ),
      _InfoField(
        label: 'Phone',
        value: client.phoneNumber,
        icon: Ph.phone,
      ),
      _InfoField(
        label: 'AiProfessional',
        value: client.aiProfessional?.name ?? '',
        icon: Ph.userCircle,
      ),
      _InfoField(
        label: 'Owner',
        value: client.owner?.name ?? '',
        icon: Ph.userCircle,
      ),
      _InfoField(
        label: 'Note',
        value: client.note,
        icon: Ph.note,
      ),
      _InfoField(
        label: 'Source',
        value: client.sourcePath,
        icon: Ph.link,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth > 640 ? 2 : 1;
        return Wrap(
          spacing: 32,
          runSpacing: 0,
          children: [
            for (int i = 0; i < fields.length; i += columns)
              SizedBox(
                width: constraints.maxWidth.isFinite
                    ? (constraints.maxWidth - 32 * (columns - 1)) / columns
                    : null,
                child: Column(
                  children: fields.skip(i).take(columns).toList(),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// ---------------------------------------------------------------------
/// Activity tab
/// ---------------------------------------------------------------------

class _ActivityTab extends ConsumerWidget {
  const _ActivityTab({required this.clientId});

  final String clientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final activitiesAsync = ref.watch(clientActivityProvider(clientId));

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(clientActivityProvider(clientId));
        await ref.read(clientActivityProvider(clientId).future);
      },
      child: activitiesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => _TabError(
          message: '$e',
          onRetry: () => ref.invalidate(clientActivityProvider(clientId)),
        ),
        data: (activities) => activities.isEmpty
            ? ListView(
                children: [
                  const SizedBox(height: 96),
                  Icon(Ph.clock, size: 56, color: theme.disabledColor),
                  const SizedBox(height: 16),
                  Center(
                    child: Text(
                      'No activity recorded yet.',
                      style: theme.textTheme.bodyLarge,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: TextButton.icon(
                      icon: const Icon(Ph.plus),
                      label: const Text('Add the first activity'),
                      onPressed: () {
                        final state = context
                            .findAncestorStateOfType<_ClientDetailDialogState>();
                        state?._tabs.animateTo(2);
                      },
                    ),
                  ),
                ],
              )
            : ListView.separated(
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: activities.length,
                separatorBuilder: (_, _) =>
                    const Divider(height: 1, indent: 64),
                itemBuilder: (context, i) =>
                    _ActivityTile(activity: activities[i]),
              ),
      ),
    );
  }
}

/// One activity row: operation icon, label, date, user and note.
class _ActivityTile extends StatelessWidget {
  const _ActivityTile({required this.activity});

  final ActivityRecord activity;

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

  IconData get _icon => switch (activity.operation) {
        'note' => Ph.note,
        'call' => Ph.phone,
        'email' => Ph.envelope,
        'task' => Ph.checkSquare,
        'entitiesaved' => Ph.arrowClockwise,
        'assetsadded' => Ph.fileText,
        _ => Ph.clock,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: theme.colorScheme.secondaryContainer,
        child: Icon(_icon, size: 18, color: theme.colorScheme.onSecondaryContainer),
      ),
      title: Text(
        activity.operationLabel,
        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (activity.details.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(activity.details, style: theme.textTheme.bodySmall),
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
    );
  }
}

/// ---------------------------------------------------------------------
/// Add Activity tab
/// ---------------------------------------------------------------------

class _AddActivityTab extends ConsumerStatefulWidget {
  const _AddActivityTab({required this.client});

  final NewClientRecord client;

  @override
  ConsumerState<_AddActivityTab> createState() => _AddActivityTabState();
}

class _AddActivityTabState extends ConsumerState<_AddActivityTab> {
  final _detailsController = TextEditingController();
  String _operation = 'note';
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _detailsController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final details = _detailsController.text.trim();
    if (details.isEmpty) {
      setState(() => _error = 'Write what happened before saving.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(clientActivityProvider(widget.client.id).notifier).addActivity(
            operation: _operation,
            details: details,
          );
      _detailsController.clear();
      if (mounted) {
        // Show the new entry right away.
        final state =
            context.findAncestorStateOfType<_ClientDetailDialogState>();
        state?._tabs.animateTo(1);
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          'Log an activity on ${widget.client.name}',
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 16),
        Text('What happened?', style: theme.textTheme.labelLarge),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: _operation,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          ),
          items: [
            for (final op in _activityOperations)
              DropdownMenuItem<String>(
                value: op,
                child: Text(ActivityRecord.labelFor(op)),
              ),
          ],
          onChanged: (op) => setState(() => _operation = op ?? 'note'),
        ),
        const SizedBox(height: 16),
        Text('Details', style: theme.textTheme.labelLarge),
        const SizedBox(height: 8),
        TextField(
          controller: _detailsController,
          maxLines: 5,
          decoration: const InputDecoration(
            hintText: 'e.g. Called about the onboarding plan, follow up Friday',
            border: OutlineInputBorder(),
            alignLabelWithHint: true,
          ),
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(
            _error!,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.error),
          ),
        ],
        const SizedBox(height: 16),
        Row(
          children: [
            FilledButton.icon(
              icon: _saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Ph.paperPlaneRight),
              label: const Text('Save activity'),
              onPressed: _saving ? null : _submit,
            ),
          ],
        ),
      ],
    );
  }
}

/// Shared error state for the dialog tabs.
class _TabError extends StatelessWidget {
  const _TabError({required this.message, required this.onRetry});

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
            const Icon(Ph.warning, size: 40),
            const SizedBox(height: 12),
            Text('Could not load', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
