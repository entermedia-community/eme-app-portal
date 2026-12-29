import 'package:eme_app_sdk/eme_app_sdk.dart'
    show authProvider, currentUserProvider;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ph.dart';
import '../../theme/theme_mode.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/list_detail_layout.dart' show isWideLayout;

/// The main sections: route (see router.dart), label, icon and selected icon.
const _sections = [
  ('/dashboard', 'Dashboard', Ph.gauge, PhFill.gauge),
  ('/servers', 'Servers', Ph.database, PhFill.database),
  ('/customers', 'Customers', Ph.users, PhFill.users),
];

/// Frame around every signed-in page: navigation and account menu.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final index = _sections.indexWhere((s) => location.startsWith(s.$1));
    final selected = index < 0 ? 0 : index;
    void open(int i) => context.go(_sections[i].$1);

    if (MediaQuery.sizeOf(context).width < 720) {
      return Scaffold(
        appBar: AppBar(
          title: const BrandLogo(),
          actions: const [_AccountMenu(), SizedBox(width: 8)],
        ),
        body: child,
        bottomNavigationBar: NavigationBar(
          selectedIndex: selected,
          onDestinationSelected: open,
          destinations: [
            for (final (_, label, icon, fill) in _sections)
              NavigationDestination(
                icon: Icon(icon),
                selectedIcon: Icon(fill),
                label: label,
              ),
          ],
        ),
      );
    }

    final extended = isWideLayout(context);
    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            NavigationRail(
              extended: extended,
              minExtendedWidth: 208,
              backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
              labelType: extended
                  ? NavigationRailLabelType.none
                  : NavigationRailLabelType.all,
              selectedIndex: selected,
              onDestinationSelected: open,
              leading: const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: BrandLogo(height: 20),
              ),
              trailing: Expanded(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _AccountMenu(showName: extended),
                  ),
                ),
              ),
              destinations: [
                for (final (_, label, icon, fill) in _sections)
                  NavigationRailDestination(
                    icon: Icon(icon),
                    selectedIcon: Icon(fill),
                    label: Text(label),
                  ),
              ],
            ),
            const VerticalDivider(),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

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
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
