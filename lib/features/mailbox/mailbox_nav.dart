import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ph.dart';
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

/// The Mailbox part of the sidebar: recent mail, and the contacts with unread
/// mail.
class MailboxNav extends ConsumerWidget {
  const MailboxNav({super.key, required this.location});

  final String location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final inbox = ref.watch(inboxProvider);
    final value = inbox.value;
    final (icon, label) = switch (inbox) {
      AsyncError() => (Ph.warning, 'Mail unavailable'),
      _ when value != null && !value.connected => (Ph.plug, 'Connect email'),
      _ => (Ph.tray, 'Recent mail'),
    };

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
          child: Semantics(
            header: true,
            child: Text(
              'Mailbox',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
        _NavTile(
          icon: icon,
          label: label,
          selected: location == '/mailbox',
          onTap: () => context.go('/mailbox'),
        ),
        for (final contact in value?.unreadContacts ?? const [])
          _NavTile(
            icon: Ph.user,
            label: contact.name,
            count: contact.unread,
            selected:
                location == mailContactPath(contact.id) ||
                location.startsWith('${mailContactPath(contact.id)}/'),
            onTap: () => context.go(mailContactPath(contact.id)),
          ),
      ],
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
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
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: ListTile(
      dense: true,
      selected: selected,
      selectedTileColor: Theme.of(context).colorScheme.surfaceContainerHighest,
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
