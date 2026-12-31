import 'package:eme_app_portal/features/customers/client_panel.dart';
import 'package:eme_app_portal/features/customers/customers_page.dart';
import 'package:eme_app_portal/features/dashboard/dashboard_page.dart';
import 'package:eme_app_portal/features/servers/server_form_page.dart';
import 'package:eme_app_portal/features/servers/server_panel.dart';
import 'package:eme_app_portal/providers/customers_provider.dart';
import 'package:eme_app_portal/providers/portal_provider.dart';
import 'package:eme_app_portal/router.dart';
import 'package:eme_app_portal/theme/app_theme.dart';
import 'package:eme_app_portal/widgets/app_table.dart';
import 'package:eme_app_portal/widgets/ref_picker.dart';
import 'package:eme_app_portal/widgets/status_badge.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

void main() {
  group('customers', () {
    testWidgets('desktop: a row opens the panel beside the table', (
      tester,
    ) async {
      final container = await pumpApp(
        tester,
        user: ada,
        size: desktop,
        mediadb: FakeMediadb(),
        path: '/customers',
      );
      expect(find.text('4 clients'), findsOneWidget);
      await tester.tap(find.text('Alder Group'));
      await tester.pumpAndSettle();
      expect(find.byType(ClientPanel), findsOneWidget);
      expect(find.byWidgetPredicate((w) => w is AppTable), findsOneWidget);
      expect(
        container.read(routerProvider).state.uri.toString(),
        '/customers/c1',
      );

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.byType(ClientPanel), findsNothing);
    });

    testWidgets('phone: a card opens the client, back returns to the list', (
      tester,
    ) async {
      await pumpApp(
        tester,
        user: ada,
        mediadb: FakeMediadb(),
        path: '/customers',
      );
      expect(find.byWidgetPredicate((w) => w is AppTable), findsNothing);
      await tester.tap(find.text('Alder Group'));
      await tester.pumpAndSettle();
      expect(find.byType(ClientPanel), findsOneWidget);
      expect(find.text('Cedar Works'), findsNothing);
      await tester.tap(find.byTooltip('Back to the list'));
      await tester.pumpAndSettle();
      expect(find.text('Cedar Works'), findsOneWidget);
    });

    testWidgets('a link opens a client that the filters hide', (tester) async {
      final container = await pumpApp(
        tester,
        user: ada,
        size: desktop,
        mediadb: FakeMediadb(),
      );
      container.read(clientQueryProvider.notifier).setText('cedar');
      container.read(routerProvider).go('/customers/c1?tab=activity');
      await tester.pumpAndSettle();
      expect(find.text('1 client'), findsOneWidget);
      expect(find.text('Alder Group'), findsOneWidget);
      expect(find.text('Sent the quote'), findsOneWidget);
    });

    testWidgets('an unknown client says so', (tester) async {
      await pumpApp(
        tester,
        user: ada,
        mediadb: FakeMediadb(),
        path: '/customers/nope',
      );
      expect(find.text('This client does not exist'), findsOneWidget);
    });

    testWidgets('the AiProfessional filter can be cleared', (tester) async {
      final container = await pumpApp(
        tester,
        user: ada,
        size: desktop,
        mediadb: FakeMediadb(),
        path: '/customers',
      );
      container.read(clientQueryProvider.notifier).setProfessional('dana');
      await tester.pumpAndSettle();
      expect(find.text('1 client'), findsOneWidget);
      container.read(clientQueryProvider.notifier).setProfessional(null);
      await tester.pumpAndSettle();
      expect(find.text('4 clients'), findsOneWidget);
    });

    testWidgets('search asks the server, a header sorts', (tester) async {
      await pumpApp(
        tester,
        user: ada,
        size: desktop,
        mediadb: FakeMediadb(),
        path: '/customers',
      );
      double y(String name) => tester.getTopLeft(find.text(name)).dy;
      expect(y('Alder Group'), lessThan(y('Dune Records')));
      await tester.tap(find.byTooltip('Sort by name'));
      await tester.pumpAndSettle();
      expect(y('Alder Group'), greaterThan(y('Dune Records')));

      await tester.enterText(find.byType(TextField).first, 'harbor');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.text('Bright Harbor'), findsOneWidget);
      expect(find.text('1 client'), findsOneWidget);
    });

    testWidgets('assigning an AiProfessional reports failure and success', (
      tester,
    ) async {
      final mediadb = FakeMediadb()..putError = 'Read only';
      await pumpApp(tester, user: ada, mediadb: mediadb, path: '/customers/c2');
      await tester.tap(find.text('Unassigned'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lee Park').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Could not save: Read only'), findsOneWidget);

      ScaffoldMessenger.of(tester.element(find.byType(ClientPanel)))
          .clearSnackBars();
      mediadb.putError = null;
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Bright Harbor assigned to Lee Park'), findsOneWidget);
      expect(mediadb.puts.single.$3, {
        'emeaiprofessional': {'id': 'lee'},
      });
    });

    testWidgets('a new contact is checked, saved and opened', (tester) async {
      final mediadb = FakeMediadb();
      final container = await pumpApp(
        tester,
        user: ada,
        size: desktop,
        mediadb: mediadb,
        path: '/customers',
      );
      await tester.tap(find.text('New contact'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email'),
        'elm',
      );
      await tester.tap(find.text('Create contact'));
      await tester.pumpAndSettle();
      expect(find.text('Name is required'), findsOneWidget);
      expect(find.text('Enter a valid email address'), findsOneWidget);
      expect(mediadb.puts, isEmpty);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Name'),
        'Elm House',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email'),
        ' hello@elm.example.com ',
      );
      await tester.tap(find.text('None'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lee Park').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create contact'));
      await tester.pumpAndSettle();
      expect(mediadb.puts.single.$1, 'emecontact');
      expect(mediadb.puts.single.$3, {
        'name': 'Elm House',
        'email': 'hello@elm.example.com',
        'clientstatus': 'No activity',
        'emeaiprofessional': {'id': 'lee'},
        'owner': {'id': 'ada'},
      });
      expect(
        container.read(routerProvider).state.uri.toString(),
        '/customers/new4',
      );
      expect(find.byType(ClientPanel), findsOneWidget);
      expect(find.text('5 clients'), findsOneWidget);
    });

    testWidgets('a new contact goes to the AiProfessional the user owns', (
      tester,
    ) async {
      final mediadb = FakeMediadb();
      mediadb.tables['emeaiprofessional']![0]['owner'] = {'id': 'someone'};
      mediadb.tables['emeaiprofessional']![1]['owner'] = {'id': 'ada'};
      await pumpApp(
        tester,
        user: ada,
        size: desktop,
        mediadb: mediadb,
        path: '/customers',
      );
      await tester.tap(find.text('New contact'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Name'),
        'Elm House',
      );
      await tester.tap(find.text('Create contact'));
      await tester.pumpAndSettle();
      expect(mediadb.puts.single.$3, {
        'name': 'Elm House',
        'clientstatus': 'No activity',
        'emeaiprofessional': {'id': 'lee'},
        'owner': {'id': 'ada'},
      });
    });

    testWidgets('an edited contact is saved and shown', (tester) async {
      final mediadb = FakeMediadb();
      final container = await pumpApp(
        tester,
        user: ada,
        size: desktop,
        mediadb: mediadb,
        path: '/customers/c1',
      );
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(
        container.read(routerProvider).state.uri.toString(),
        '/customers/c1/edit',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Name'),
        'Alder Partners',
      );
      await tester.enterText(find.widgetWithText(TextFormField, 'Phone'), '');
      await tester.tap(find.text('Dana Reyes').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lee Park').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(mediadb.puts.single.$1, 'emecontact');
      expect(mediadb.puts.single.$2, 'c1');
      expect(mediadb.puts.single.$3, {
        'name': 'Alder Partners',
        'email': 'office@alder.example.com',
        'phonenumber': '',
        'longcaption': 'Asked about moving their archive.',
        'emeaiprofessional': {'id': 'lee'},
      });
      expect(find.text('Contact saved'), findsOneWidget);
      expect(find.text('Save changes'), findsNothing);
      expect(find.text('Alder Partners'), findsNWidgets(2));
      // The picker in the panel follows.
      expect(
        tester
            .widget<RefPicker>(
              find.descendant(
                of: find.byType(ClientPanel),
                matching: find.byType(RefPicker),
              ),
            )
            .selected
            ?.id,
        'lee',
      );
    });

    testWidgets('an edit keeps the AiProfessional and an odd imported email', (
      tester,
    ) async {
      final mediadb = FakeMediadb();
      mediadb.tables['emecontact']![0]['email'] = 'a@example.com; b';
      await pumpApp(
        tester,
        user: ada,
        size: desktop,
        mediadb: mediadb,
        path: '/customers/c1/edit',
      );
      await tester.enterText(find.widgetWithText(TextFormField, 'Note'), 'Hi');
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(mediadb.puts.single.$3, {
        'name': 'Alder Group',
        'email': 'a@example.com; b',
        'phonenumber': '+1 555 0100',
        'longcaption': 'Hi',
      });
    });

    testWidgets('editing an unknown contact says so', (tester) async {
      await pumpApp(
        tester,
        user: ada,
        mediadb: FakeMediadb(),
        path: '/customers/nope/edit',
      );
      expect(find.text('This contact does not exist'), findsOneWidget);
    });

    testWidgets('logging an activity adds it to the list', (tester) async {
      final mediadb = FakeMediadb();
      await pumpApp(
        tester,
        user: ada,
        mediadb: mediadb,
        path: '/customers/c1?tab=activity',
      );
      await tester.tap(find.text('Log activity'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'What happened?'),
        'Signed the contract',
      );
      await tester.tap(find.text('Save activity'));
      await tester.pumpAndSettle();
      expect(find.text('Signed the contract'), findsOneWidget);
      expect(find.text('Log activity'), findsOneWidget);
      expect(mediadb.puts.map((p) => p.$1), [
        'entityactivityhistory',
        'emecontact',
      ]);
    });
  });

  group('servers', () {
    testWidgets('deploy only runs after confirming', (tester) async {
      final container = await pumpApp(
        tester,
        user: ada,
        size: desktop,
        mediadb: FakeMediadb(),
        path: '/servers/s1',
      );
      await tester.tap(find.text('Deploy'));
      await tester.pumpAndSettle();
      expect(find.text('Deploy Acme Media?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(container.read(deployProvider('s1')).error, isNull);

      await tester.tap(find.text('Deploy'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Deploy').last);
      await tester.pumpAndSettle();
      // Tests are built without DEPLOY_SCENARIO, so the run reports that.
      expect(
        find.text('No deploy scenario configured (DEPLOY_SCENARIO).'),
        findsOneWidget,
      );
      expect(find.byTooltip('Deploy failed'), findsOneWidget);
    });

    testWidgets('a new server is saved and opened', (tester) async {
      final mediadb = FakeMediadb();
      final container = await pumpApp(
        tester,
        user: ada,
        size: desktop,
        mediadb: mediadb,
        path: '/servers/new',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Name'),
        'Elm House',
      );
      await tester.tap(find.text('Create server'));
      await tester.pumpAndSettle();
      expect(mediadb.puts.single.$3, {'name': 'Elm House', 'membercount': '0'});
      expect(find.byType(ServerFormPage), findsNothing);
      expect(find.byType(ServerPanel), findsOneWidget);
      expect(find.text('Elm House'), findsWidgets);
      expect(
        container.read(routerProvider).state.uri.toString(),
        '/servers/new4',
      );
    });

    testWidgets('an edit sends cleared fields and asks before leaving', (
      tester,
    ) async {
      final mediadb = FakeMediadb();
      await pumpApp(
        tester,
        user: ada,
        size: desktop,
        mediadb: mediadb,
        path: '/servers/s1/edit',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Description'),
        '',
      );
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsOneWidget);
      await tester.tap(find.text('Keep editing'));
      await tester.pumpAndSettle();
      expect(find.byType(ServerFormPage), findsOneWidget);

      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsNothing);
      expect(find.byType(ServerFormPage), findsNothing);
      expect(mediadb.puts.single.$3, containsPair('serverdescription', ''));
      expect(mediadb.puts.single.$3['hostmachine'], {'id': 'h1'});
      expect(mediadb.puts.single.$3['emeaiprofessional'], [
        {'id': 'dana'},
      ]);
    });

    testWidgets('leaving an unchanged form does not ask', (tester) async {
      await pumpApp(
        tester,
        user: ada,
        size: desktop,
        mediadb: FakeMediadb(),
        path: '/servers/s1/apps/a1/edit',
      );
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsNothing);
      expect(find.byType(ServerPanel), findsOneWidget);
    });
  });

  group('dashboard', () {
    testWidgets('a count opens the filtered list', (tester) async {
      await pumpApp(tester, user: ada, size: desktop, mediadb: FakeMediadb());
      await tester.tap(find.text('No activity'));
      await tester.pumpAndSettle();
      expect(find.byType(CustomersPage), findsOneWidget);
      expect(find.text('1 client'), findsOneWidget);
      expect(find.text('Dune Records'), findsOneWidget);
    });

    testWidgets('an activity opens the client on Activity', (tester) async {
      await pumpApp(tester, user: ada, size: desktop, mediadb: FakeMediadb());
      await tester.ensureVisible(find.text('Sent the quote'));
      await tester.tap(find.text('Sent the quote'));
      await tester.pumpAndSettle();
      expect(find.text('Log activity'), findsOneWidget);
    });

    testWidgets('one failing block leaves the others', (tester) async {
      await pumpApp(
        tester,
        user: ada,
        size: desktop,
        mediadb: FakeMediadb()..failing.add('emeserver'),
      );
      expect(find.text('No access to emeserver'), findsOneWidget);
      expect(find.text('No activity'), findsOneWidget);
      expect(find.byType(DashboardPage), findsOneWidget);
    });
  });

  // An overflow fails the test by itself.
  for (final size in const [Size(360, 640), Size(800, 700), desktop]) {
    for (final path in const [
      '/dashboard',
      '/servers',
      '/servers/s1',
      '/servers/s1/edit',
      '/servers/s1/apps/new',
      '/customers',
      '/customers/new',
      '/customers/c1',
      '/customers/c1/edit',
      '/customers/c1?tab=activity',
      '/groups',
      '/groups/new',
      '/groups/g1',
      '/groups/g1/details',
      '/groups/g1/goals',
      '/groups/g1/goals/new',
      '/groups/g1/goals/goal/p1/edit',
      '/groups/g1/goals/goal/p1/task',
      '/groups/g1/goals/goal/p1/task/t1',
      '/groups/g1/goals/goal/p1/task/t1/role',
      '/groups/g1/details/edit',
      '/mailbox',
      '/mailbox/account',
      '/mailbox/c1',
      '/mailbox/c1/in.1.3',
    ]) {
      testWidgets('$path fits ${size.width.toInt()}px', (tester) async {
        await pumpApp(
          tester,
          user: ada,
          size: size,
          mediadb: FakeMediadb()..mailConnected = true,
          path: path,
        );
        expect(tester.takeException(), isNull);
      });
    }
  }

  test('status colors have at least 4.5:1 contrast', () {
    for (final colors in [StatusColors.light, StatusColors.dark]) {
      for (final tone in StatusTone.values) {
        final a = colors.text(tone).computeLuminance();
        final b = colors.background(tone).computeLuminance();
        final ratio = a > b ? (a + .05) / (b + .05) : (b + .05) / (a + .05);
        expect(ratio, greaterThan(4.5), reason: '$tone');
      }
    }
    expect(serverStatusTone('something new'), StatusTone.neutral);
  });
}
