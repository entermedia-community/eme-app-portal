import 'package:eme_app_sdk/eme_app_sdk.dart' show authProvider;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'features/auth/login_page.dart';
import 'features/customers/contact_form_page.dart';
import 'features/customers/customers_page.dart';
import 'features/dashboard/dashboard_page.dart';
import 'features/groups/group_form_page.dart';
import 'features/groups/groups_page.dart';
import 'features/mailbox/compose_page.dart';
import 'features/mailbox/connect_mail_form.dart';
import 'features/mailbox/mailbox_page.dart';
import 'features/servers/app_form_page.dart';
import 'features/servers/server_form_page.dart';
import 'features/servers/servers_page.dart';
import 'features/shell/app_shell.dart';
import 'widgets/form_dialog.dart';
import 'widgets/record_form.dart' show unsavedChangesProvider;

/// Where a signed-in user starts.
const homePath = '/dashboard';

/// Pages behind the login are routes of the [ShellRoute]. The redirect sends
/// signed-out users to the login and brings them back to the page they wanted.
final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref.listen(authProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  final rootKey = GlobalKey<NavigatorState>();

  /// Asks before a form with unsaved changes is left, also with the browser's
  /// back button. Signing out never asks.
  Future<bool> confirmLeave(BuildContext context, GoRouterState _) async {
    final unsaved = ref.read(unsavedChangesProvider.notifier);
    if (!ref.read(unsavedChangesProvider)) return true;
    final leave =
        !ref.read(authProvider).isAuthenticated ||
        (await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Discard changes?'),
                content: const Text('Your changes are not saved.'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text('Keep editing'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(true),
                    child: const Text('Discard'),
                  ),
                ],
              ),
            ) ??
            false);
    if (leave) unsaved.set(false);
    return leave;
  }

  /// A form opens on top of the page it belongs to.
  GoRoute form(
    String path,
    Widget Function(Map<String, String> ids) page, {
    bool sheet = false,
  }) => GoRoute(
    path: path,
    parentNavigatorKey: rootKey,
    onExit: confirmLeave,
    pageBuilder: (_, state) => formDialogPage(
      key: state.pageKey,
      sheet: sheet,
      child: page(state.pathParameters),
    ),
  );

  final router = GoRouter(
    navigatorKey: rootKey,
    initialLocation: homePath,
    refreshListenable: refresh,
    redirect: (context, state) {
      const gates = {'/', '/splash', '/login'};
      final auth = ref.read(authProvider);
      final here = state.matchedLocation;
      final from = gates.contains(here)
          ? state.uri.queryParameters['from']
          : state.uri.toString();

      String? gate(String path) => here == path
          ? null
          : Uri(
              path: path,
              queryParameters: from == null ? null : {'from': from},
            ).toString();

      if (auth.isRestoring) return gate('/splash');
      if (!auth.isAuthenticated) return gate('/login');
      if (!gates.contains(here)) return null;
      return from != null && from.startsWith('/') ? from : homePath;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const _Splash()),
      GoRoute(path: '/login', builder: (_, _) => const LoginPage()),
      ShellRoute(
        builder: (_, state, child) =>
            AppShell(location: state.matchedLocation, child: child),
        routes: [
          GoRoute(
            path: homePath,
            pageBuilder: (_, _) =>
                const NoTransitionPage(child: DashboardPage()),
          ),
          // The list and an opened record share a page key, so the list keeps
          // its state when the selection changes.
          GoRoute(
            path: '/servers',
            pageBuilder: (_, _) => const NoTransitionPage(
              key: ValueKey('servers'),
              child: ServersPage(),
            ),
            routes: [form('new', (_) => const ServerFormPage())],
          ),
          GoRoute(
            path: '/servers/:id',
            pageBuilder: (_, state) => NoTransitionPage(
              key: const ValueKey('servers'),
              child: ServersPage(selectedId: state.pathParameters['id']),
            ),
            routes: [
              form('edit', (ids) => ServerFormPage(serverId: ids['id'])),
              form('apps/new', (ids) => AppFormPage(serverId: ids['id']!)),
              form(
                'apps/:appId/edit',
                (ids) => AppFormPage(serverId: ids['id']!, appId: ids['appId']),
              ),
            ],
          ),
          GoRoute(
            path: '/customers',
            pageBuilder: (_, _) => const NoTransitionPage(
              key: ValueKey('customers'),
              child: CustomersPage(),
            ),
            routes: [form('new', (_) => const ContactFormPage())],
          ),
          GoRoute(
            path: '/customers/:id',
            pageBuilder: (_, state) => NoTransitionPage(
              key: const ValueKey('customers'),
              child: CustomersPage(
                selectedId: state.pathParameters['id'],
                showActivity: state.uri.queryParameters['tab'] == 'activity',
              ),
            ),
            routes: [
              form('edit', (ids) => ContactFormPage(contactId: ids['id'])),
            ],
          ),
          GoRoute(
            path: '/groups',
            pageBuilder: (_, _) => const NoTransitionPage(
              key: ValueKey('groups'),
              child: GroupsPage(),
            ),
            routes: [form('new', (_) => const GroupFormPage())],
          ),
          GoRoute(
            path: '/groups/:id',
            pageBuilder: (_, state) => NoTransitionPage(
              key: const ValueKey('groups'),
              child: GroupsPage(selectedId: state.pathParameters['id']),
            ),
            routes: [form('edit', (ids) => GroupFormPage(groupId: ids['id']))],
          ),
          GoRoute(
            path: '/mailbox',
            pageBuilder: (_, _) =>
                const NoTransitionPage(child: MailboxPage()),
            routes: [
              form('account', (_) => const EditMailAccountPage()),
              form('compose', (_) => const ComposePage(), sheet: true),
            ],
          ),
          GoRoute(
            path: '/mailbox/:contactId',
            pageBuilder: (_, state) => NoTransitionPage(
              key: const ValueKey('conversation'),
              child: ConversationPage(
                contactId: state.pathParameters['contactId']!,
              ),
            ),
            // Found before the message route below.
            routes: [
              form(
                'compose',
                (ids) => ComposePage(contactId: ids['contactId']),
                sheet: true,
              ),
            ],
          ),
          GoRoute(
            path: '/mailbox/:contactId/:messageId',
            onExit: confirmLeave, // a reply that is not sent
            pageBuilder: (_, state) => NoTransitionPage(
              key: const ValueKey('conversation'),
              child: ConversationPage(
                contactId: state.pathParameters['contactId']!,
                messageId: state.pathParameters['messageId'],
              ),
            ),
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}
