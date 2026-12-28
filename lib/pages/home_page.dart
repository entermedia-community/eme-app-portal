import 'package:eme_app_sdk/eme_app_sdk.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/ph.dart';
import 'customers_page.dart';
import 'dashboard_page.dart';
import 'servers_page.dart';

/// The menu entries of the left navigation. Order matches `_menu`.
enum PortalMenu { dashboard, servers, customers }

const _menu = <(PortalMenu, String, IconData, IconData)>[
  (PortalMenu.dashboard, 'Dashboard', Ph.gauge, PhFill.gauge),
  (PortalMenu.servers, 'Servers', Ph.database, PhFill.database),
  (PortalMenu.customers, 'Customers', Ph.users, PhFill.users),
];

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  PortalMenu _selected = PortalMenu.dashboard;

  void _select(PortalMenu entry) {
    setState(() => _selected = entry);
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 720;
        final title = switch (_selected) {
          PortalMenu.servers => 'Servers',
          PortalMenu.customers => 'Customers',
          PortalMenu.dashboard => 'Dashboard',
        };

        Widget body = switch (_selected) {
          PortalMenu.servers => const ServersPage(),
          PortalMenu.customers => const CustomersPage(),
          PortalMenu.dashboard => const DashboardPage(),
        };

        if (wide) {
          return Scaffold(
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: _selected.index,
                  onDestinationSelected: (i) => _select(_menu[i].$1),
                  labelType: NavigationRailLabelType.selected,
                  leading: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Center(
                      child: Image.asset(
                        'assets/images/eme-logo.png',
                        height: 20,
                      ),
                    ),
                  ),
                  trailing: Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: IconButton(
                          icon: const Icon(Ph.signOut),
                          tooltip: 'Sign out',
                          onPressed: () =>
                              ref.read(authProvider.notifier).logout(),
                        ),
                      ),
                    ),
                  ),
                  destinations: [
                    for (final (_, label, icon, fill) in _menu)
                      NavigationRailDestination(
                        icon: Icon(icon),
                        selectedIcon: Icon(fill),
                        label: Text(label),
                      ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: body),
              ],
            ),
          );
        }

        return Scaffold(
          key: _scaffoldKey,
          appBar: AppBar(
            leading: IconButton(
              icon: const Icon(Ph.list),
              tooltip: 'Menu',
              onPressed: () => _scaffoldKey.currentState?.openDrawer(),
            ),
            title: Text(title),
            actions: [
              IconButton(
                icon: const Icon(Ph.signOut),
                tooltip: 'Sign out',
                onPressed: () => ref.read(authProvider.notifier).logout(),
              ),
            ],
          ),
          drawer: Drawer(
            child: SafeArea(
              child: ListView(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
                    child: Center(
                      child: Image.asset(
                        'assets/images/eme-logo.png',
                        height: 28,
                      ),
                    ),
                  ),
                  for (final (entry, label, icon, fill) in _menu)
                    ListTile(
                      leading: Icon(_selected == entry ? fill : icon),
                      title: Text(label),
                      selected: _selected == entry,
                      onTap: () => _select(entry),
                    ),
                ],
              ),
            ),
          ),
          body: body,
        );
      },
    );
  }
}
