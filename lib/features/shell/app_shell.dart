import 'package:eme_app_sdk/eme_app_sdk.dart'
    show authProvider, currentUserProvider;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ph.dart';
import '../../theme/theme_mode.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/list_detail_layout.dart' show isWideLayout;
import '../mailbox/compose_window.dart';
import '../mailbox/mailbox_nav.dart';

/// The main sections: route (see router.dart), label, icon and selected icon.
const _sections = [
  ('/dashboard', 'Dashboard', Ph.gauge, PhFill.gauge),
  ('/servers', 'Servers', Ph.database, PhFill.database),
  ('/customers', 'Contacts', Ph.users, PhFill.users),
  ('/groups', 'Groups', Ph.usersThree, PhFill.usersThree),
];

/// A section of its own in the wide sidebar ([MailboxNav]), and one more
/// destination where there is only room for icons.
const _mailbox = ('/mailbox', 'Mailbox', Ph.envelope, PhFill.envelope);

/// Of the sidebar, or the bar at the bottom of small screens.
const navigationKey = ValueKey('navigation');

/// Frame around every signed-in page: navigation and account menu.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final small = MediaQuery.sizeOf(context).width < 720;
    // Here and not in a page, so a draft stays open on the way to another one.
    return Stack(
      fit: StackFit.expand,
      children: [
        _frame(context),
        ComposeWindow(
          fullScreen: small,
          barBottom: small
              ? _navigationBarHeight + MediaQuery.paddingOf(context).bottom
              : 0,
        ),
      ],
    );
  }

  Widget _frame(BuildContext context) {
    final extended = isWideLayout(context);
    final scheme = Theme.of(context).colorScheme;
    final buttons = [
      for (final (path, label, icon, fill) in [
        ..._sections,
        if (!extended) _mailbox,
      ])
        if (location.startsWith(path) case final selected)
          extended
              ? NavTile(
                  icon: selected ? fill : icon,
                  label: label,
                  selected: selected,
                  onTap: () => context.go(path),
                )
              : _NavButton(
                  icon: selected ? fill : icon,
                  label: label,
                  selected: selected,
                  unreadMail: path == _mailbox.$1,
                  onTap: () => context.go(path),
                ),
    ];

    if (MediaQuery.sizeOf(context).width < 720) {
      return Scaffold(
        appBar: AppBar(
          title: const BrandLogo(),
          actions: const [_AccountMenu(), SizedBox(width: 8)],
        ),
        body: child,
        bottomNavigationBar: Material(
          key: navigationKey,
          color: scheme.surfaceContainer,
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: _navigationBarHeight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final button in buttons) Expanded(child: button),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Material(
              key: navigationKey,
              color: scheme.surfaceContainerLow,
              child: SizedBox(
                width: extended ? _sidebarWidth : _railWidth,
                child: Column(
                  children: [
                    const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 16,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: BrandLogo(height: 20),
                      ),
                    ),
                    if (extended) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Column(spacing: 4, children: buttons),
                      ),
                      Expanded(child: MailboxNav(location: location)),
                    ] else
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          children: [
                            for (final button in buttons)
                              SizedBox(height: 64, child: button),
                          ],
                        ),
                      ),
                    _AccountMenu(showName: extended),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
            const VerticalDivider(),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

/// A section where there is only room for an icon above its name. All of it is
/// filled when it is the open one.
class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.unreadMail,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;

  /// Shows the number of unread emails.
  final bool unreadMail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = selected
        ? scheme.onSecondaryContainer
        : scheme.onSurfaceVariant;
    final image = Icon(icon, size: 24, color: color);
    return Padding(
      padding: const EdgeInsets.all(2),
      child: Semantics(
        selected: selected,
        button: true,
        child: Material(
          color: selected ? scheme.secondaryContainer : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                unreadMail ? UnreadMailBadge(child: image) : image,
                const SizedBox(height: 4),
                // As much as fits in the fixed height.
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.3,
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: color,
                      fontWeight: selected ? FontWeight.w600 : null,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

const _sidebarWidth = 208.0;
const _railWidth = 88.0;

/// The minimized draft stays clear of it.
const _navigationBarHeight = 80.0;

const _themes = [
  (ThemeMode.system, 'System theme', Ph.monitor),
  (ThemeMode.light, 'Light theme', Ph.sun),
  (ThemeMode.dark, 'Dark theme', Ph.moon),
];

/// Who is signed in, the theme, and signing out.
class _AccountMenu extends ConsumerWidget {
  const _AccountMenu({this.showName = false});

  final bool showName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final themeMode = ref.watch(themeModeProvider);
    final email = user?.email ?? '';
    final fullName = [
      user?.firstname ?? '',
      user?.lastname ?? '',
    ].where((s) => s.isNotEmpty).join(' ');
    final name = fullName.isEmpty ? email : fullName;

    return PopupMenuButton<void>(
      tooltip: 'Account',
      itemBuilder: (_) => [
        PopupMenuItem(
          enabled: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Text(name), if (name != email) Text(email)],
          ),
        ),
        const PopupMenuDivider(),
        for (final (mode, label, icon) in _themes)
          PopupMenuItem(
            onTap: () => ref.read(themeModeProvider.notifier).set(mode),
            child: Semantics(
              selected: mode == themeMode,
              child: Row(
                children: [
                  Icon(icon, size: 20),
                  const SizedBox(width: 12),
                  Expanded(child: Text(label)),
                  if (mode == themeMode) const Icon(Ph.check, size: 18),
                ],
              ),
            ),
          ),
        const PopupMenuDivider(),
        PopupMenuItem(
          onTap: ref.read(authProvider.notifier).logout,
          child: const Row(
            children: [
              Icon(Ph.signOut, size: 20),
              SizedBox(width: 12),
              Text('Sign out'),
            ],
          ),
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Ph.userCircle, size: 28),
            if (showName) ...[
              const SizedBox(width: 8),
              SizedBox(
                width: 140,
                child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
