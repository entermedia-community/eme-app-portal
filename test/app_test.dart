import 'package:eme_app_portal/core/ph.dart';
import 'package:eme_app_portal/features/customers/customers_page.dart';
import 'package:eme_app_portal/features/dashboard/dashboard_page.dart';
import 'package:eme_app_portal/features/servers/server_form_page.dart';
import 'package:eme_app_portal/features/servers/servers_page.dart';
import 'package:eme_app_portal/features/shell/app_shell.dart';
import 'package:eme_app_portal/providers/portal_provider.dart';
import 'package:eme_app_portal/router.dart';
import 'package:eme_app_portal/theme/theme_mode.dart';
import 'package:eme_app_sdk/eme_app_sdk.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

Future<void> _enterCode(WidgetTester tester, String code) async {
  final boxes = find.descendant(
    of: find.byType(EmeOtpField),
    matching: find.byType(EditableText),
  );
  for (var i = 0; i < code.length; i++) {
    await tester.enterText(boxes.at(i), code[i]);
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a signed-out user gets the login', (tester) async {
    await pumpApp(tester);
    expect(find.byType(EmeAuthView), findsOneWidget);
    expect(find.byType(AppShell), findsNothing);
  });

  testWidgets('a signed-in user gets the dashboard', (tester) async {
    await pumpApp(tester, user: ada);
    expect(find.byType(DashboardPage), findsOneWidget);
    expect(find.byType(EmeAuthView), findsNothing);
  });

  testWidgets('login survives a wrong code and returns to the requested page', (
    tester,
  ) async {
    final container = await pumpApp(tester);
    container.read(routerProvider).go('/customers');
    await tester.pumpAndSettle();
    expect(find.byType(EmeAuthView), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('eme-auth-email')),
      'ada@example.com',
    );
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    await _enterCode(tester, '000000');
    expect(find.text('Wrong code'), findsOneWidget);
    expect(find.byType(EmeOtpField), findsOneWidget);

    await _enterCode(tester, '123456');
    expect(find.byType(CustomersPage), findsOneWidget);
  });

  testWidgets('the bottom navigation opens a section', (tester) async {
    await pumpApp(tester, user: ada);
    await tester.tap(
      find.descendant(
        of: find.byKey(navigationKey),
        matching: find.text('Servers'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ServersPage), findsOneWidget);
  });

  for (final (size, minWidth, minHeight) in const [
    (Size(360, 640), 60.0, 56.0), // bottom bar
    (Size(800, 700), 70.0, 56.0), // icons with names
    (desktop, 180.0, 40.0), // sidebar
  ]) {
    testWidgets('the open section is filled as a whole at ${size.width}', (
      tester,
    ) async {
      await pumpApp(tester, user: ada, size: size, path: '/servers');
      Finder inMenu(Finder finder) =>
          find.descendant(of: find.byKey(navigationKey), matching: finder);
      final color = Theme.of(tester.element(inMenu(find.text('Servers'))))
          .colorScheme
          .secondaryContainer;
      final filled = inMenu(
        find.byWidgetPredicate(
          (w) =>
              w is Material && w.color == color ||
              w is ListTile && w.selected && w.selectedTileColor == color,
        ),
      );
      final box = tester.getRect(filled);
      expect(box.width, greaterThan(minWidth));
      expect(box.height, greaterThanOrEqualTo(minHeight));
      expect(
        box.contains(tester.getCenter(inMenu(find.text('Servers')))),
        isTrue,
      );
      expect(
        box.contains(tester.getCenter(inMenu(find.byIcon(PhFill.database)))),
        isTrue,
      );
    });
  }

  testWidgets('the account menu shows the user and signs out', (tester) async {
    await pumpApp(tester, user: ada);
    await tester.tap(find.byTooltip('Account'));
    await tester.pumpAndSettle();
    expect(find.text('ada@example.com'), findsOneWidget);
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.byType(EmeAuthView), findsOneWidget);
  });

  testWidgets('the theme is switched in the account menu and remembered', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    expect(await loadThemeMode(), ThemeMode.system);
    await pumpApp(tester, user: ada);
    Brightness brightness() =>
        Theme.of(tester.element(find.byType(DashboardPage))).brightness;
    expect(brightness(), Brightness.light);

    await tester.tap(find.byTooltip('Account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark theme'));
    await tester.pumpAndSettle();
    expect(brightness(), Brightness.dark);
    expect(await loadThemeMode(), ThemeMode.dark);
  });

  testWidgets('signing out closes an open form and shows the login', (
    tester,
  ) async {
    final container = await pumpApp(tester, user: ada, size: desktop);
    await tester.tap(find.byIcon(Ph.database));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New server'));
    await tester.pumpAndSettle();
    expect(find.byType(ServerFormPage), findsOneWidget);
    // The form covers the navigation, as a full page.
    expect(find.byKey(navigationKey).hitTestable(), findsNothing);

    // Unsaved input does not hold up signing out.
    await tester.enterText(find.byType(TextFormField).first, 'Draft');
    await container.read(authProvider.notifier).logout();
    await tester.pumpAndSettle();
    expect(find.byType(EmeAuthView), findsOneWidget);
    expect(find.byType(ServerFormPage), findsNothing);
  });

  test('another user gets a new service, so no data is carried over', () async {
    final container = ProviderContainer(
      overrides: [
        authServiceProvider.overrideWithValue(FakeAuthService(user: ada)),
      ],
    );
    addTearDown(container.dispose);
    container.read(authProvider);
    await pumpEventQueue();
    final before = container.read(mediadbServiceProvider);
    container
        .read(authProvider.notifier)
        .updateUser(EmUser.fromJson({'id': 'bob'}));
    expect(container.read(mediadbServiceProvider), isNot(same(before)));
  });
}
