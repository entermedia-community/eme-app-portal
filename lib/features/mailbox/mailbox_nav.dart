import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ph.dart';
import '../../providers/customers_provider.dart';
import '../../providers/mailbox_provider.dart';

String mailContactPath(String contactId) =>
    '/mailbox/${Uri.encodeComponent(contactId)}';

String mailMessagePath(String contactId, String messageId) =>
    '${mailContactPath(contactId)}/${Uri.encodeComponent(messageId)}';

/// The number of unread emails from contacts on top of an icon.
class UnreadMailBadge extends ConsumerWidget {
  const UnreadMailBadge({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(inboxProvider).value?.unread ?? 0;
    return Badge.count(count: unread, isLabelVisible: unread > 0, child: child);
  }
}

/// The Mailbox part of the sidebar: a scrolling list of the contacts with an
/// email address, recent mail first. Its title opens the mailbox page, and
/// the button beside it loads the mail again.
class MailboxNav extends ConsumerWidget {
  const MailboxNav({super.key, required this.location});

  final String location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final inbox = ref.watch(inboxProvider);
    final value = inbox.value;
    // Only when there is something to do about it.
    final problem = switch (inbox) {
      AsyncError() => (Ph.warning, 'Mail unavailable'),
      _ when value != null && !value.connected => (Ph.plug, 'Connect email'),
      _ => null,
    };
    final contacts = ref.watch(mailContactsProvider);
    final loading = ref.watch(allClientsProvider).isLoading;
    final refreshing = inbox.isLoading || loading;
    return CustomScrollView(
      slivers: [
        PinnedHeaderSliver(
          child: Material(
            color: theme.colorScheme.surfaceContainerLow, // of the sidebar
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 16, 12, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          header: true,
                          button: true,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => context.go('/mailbox'),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              child: Text(
                                'Mailbox',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: refreshing
                            ? null
                            : () {
                                ref.invalidate(inboxProvider);
                                ref.invalidate(allClientsProvider);
                              },
                        icon: refreshing
                            ? const SizedBox.square(
                                dimension: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Ph.arrowClockwise, size: 16),
                        tooltip: 'Refresh mailbox',
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  if (problem case (final icon, final label))
                    NavTile(
                      icon: icon,
                      label: label,
                      selected: location == '/mailbox',
                      onTap: () => context.go('/mailbox'),
                    )
                  else if (value != null && contacts.isEmpty && !loading)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                      child: Text(
                        'No contacts with an email address',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          sliver: SliverList.builder(
            itemCount: contacts.length,
            itemBuilder: (context, i) {
              final contact = contacts[i];
              final path = mailContactPath(contact.id);
              return NavTile(
                icon: Ph.user,
                label: contact.name,
                count: contact.unread,
                selected: location == path || location.startsWith('$path/'),
                onTap: () => context.go(path),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// A row of the sidebar, filled when it is the open page.
class NavTile extends StatelessWidget {
  const NavTile({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.count = 0,
  });

  final IconData icon;
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      type: MaterialType.transparency,
      child: ListTile(
        dense: true,
        selected: selected,
        selectedColor: scheme.onSecondaryContainer,
        selectedTileColor: scheme.secondaryContainer,
        shape: const StadiumBorder(),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
        horizontalTitleGap: 12,
        minLeadingWidth: 20,
        leading: Icon(icon, size: 18),
        title: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: count == 0 ? null : Badge.count(count: count),
        onTap: onTap,
      ),
    );
  }
}
