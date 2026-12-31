import 'dart:convert';

import 'package:eme_app_portal/core/ph.dart';
import 'package:eme_app_portal/features/groups/group_panel.dart';
import 'package:eme_app_portal/providers/groups_provider.dart';
import 'package:eme_app_portal/router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

/// A 1x1 PNG.
final png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

void main() {
  String location(ProviderContainer container) =>
      container.read(routerProvider).state.uri.toString();
  Finder field(String label) => find.widgetWithText(TextFormField, label);

  testWidgets('sidebar, list, search and members', (tester) async {
    final container = await pumpApp(
      tester,
      user: ada,
      size: desktop,
      mediadb: FakeMediadb(),
    );
    final contacts = tester.getTopLeft(find.text('Contacts').first).dy;
    final groups = tester.getTopLeft(find.text('Groups').first).dy;
    expect(groups, greaterThan(contacts));

    await tester.tap(find.text('Groups').first);
    await tester.pumpAndSettle();
    expect(find.text('2 groups'), findsOneWidget);
    expect(find.text('search keywords'), findsNothing);

    await tester.enterText(find.byType(TextField), 'design');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('1 group'), findsOneWidget);

    await tester.tap(find.text('Design'));
    await tester.pumpAndSettle();
    expect(location(container), '/groups/g1');
    await tester.tap(find.byTooltip('Group details'));
    await tester.pumpAndSettle();
    expect(location(container), '/groups/g1/details');
    expect(find.text('Members (2)'), findsOneWidget);
    expect(find.text('Grace Kim'), findsOneWidget);
    expect(find.text('Owner'), findsOneWidget);
    expect(find.byTooltip('Remove Ada Jones'), findsNothing);
  });

  testWidgets('a new group with a logo is private and opens', (tester) async {
    final mediadb = FakeMediadb();
    final container = await pumpApp(
      tester,
      user: ada,
      size: desktop,
      mediadb: mediadb,
      path: '/groups/new',
      overrides: [
        logoPickerProvider.overrideWithValue(
          () async => (name: 'logo.png', bytes: png),
        ),
      ],
    );
    await tester.tap(find.text('Create group'));
    await tester.pumpAndSettle();
    expect(find.text('Name is required'), findsOneWidget);
    expect(mediadb.groupCalls.where((c) => c.$1 == 'create'), isEmpty);

    await tester.enterText(field('Name'), ' Editors ');
    await tester.enterText(field('Description'), 'Who edits');
    await tester.tap(find.text('Choose logo'));
    await tester.pumpAndSettle();
    expect(find.text('Change logo'), findsOneWidget);
    await tester.tap(find.text('Create group'));
    await tester.pumpAndSettle();

    final call = mediadb.groupCalls.singleWhere((c) => c.$1 == 'create');
    expect(call.$2, {
      'name': 'Editors',
      'collectivedescription': 'Who edits',
      'collectiontype': '1',
      'priviacylevel': 'commercial',
    });
    expect(call.$3, ['assetportrait']);
    expect(location(container), '/groups/g3/details');
    expect(find.byType(GroupPanel), findsOneWidget);
    expect(find.text('Members (1)'), findsOneWidget);
  });

  testWidgets('a file that is no image is refused; a logo is an unsaved '
      'change', (tester) async {
    var name = 'logo.pdf';
    await pumpApp(
      tester,
      user: ada,
      size: desktop,
      mediadb: FakeMediadb(),
      path: '/groups/new',
      overrides: [
        logoPickerProvider.overrideWithValue(
          () async => (name: name, bytes: png),
        ),
      ],
    );
    await tester.tap(find.text('Choose logo'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Choose a PNG'), findsOneWidget);
    expect(find.text('Change logo'), findsNothing);

    name = 'logo.PNG';
    await tester.tap(find.text('Choose logo'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
  });

  testWidgets('people are found, added and removed', (tester) async {
    final mediadb = FakeMediadb();
    await pumpApp(
      tester,
      user: ada,
      size: desktop,
      mediadb: mediadb,
      path: '/groups/g1/details',
    );
    await tester.tap(find.text('Add people'));
    await tester.pumpAndSettle();
    final dialog = find.byType(AlertDialog);
    Finder inDialog(Finder f) => find.descendant(of: dialog, matching: f);
    expect(inDialog(find.text('Omar Diaz')), findsOneWidget);
    expect(inDialog(find.text('Grace Kim')), findsNothing); // already in it

    await tester.tap(find.byTooltip('Add Omar Diaz'));
    await tester.pumpAndSettle();
    expect(inDialog(find.byIcon(Ph.check)), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Members (3)'), findsOneWidget);

    await tester.tap(find.byTooltip('Remove Grace Kim'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(find.text('Members (2)'), findsOneWidget);
    expect(find.text('Grace Kim'), findsNothing);
    final call = mediadb.groupCalls.singleWhere(
      (c) => c.$1 == 'updateteammember',
    );
    expect(call.$2, {
      'collectionid': 'g1',
      'memberid': 'm-grace',
      'ontheteam': 'false',
    });
  });

  for (final allowed in [false, true]) {
    testWidgets('a member who is not the owner '
        '${allowed ? 'but may view settings can' : 'cannot'} remove people', (
      tester,
    ) async {
      final mediadb = FakeMediadb()..canViewSettings = allowed;
      mediadb.groups.first['owner'] = {'id': 'grace', 'name': 'Grace Kim'};
      (mediadb.groups.first['team'] as List).add({
        'id': 'm-omar',
        'userid': 'omar',
        'firstName': 'Omar',
      });
      await pumpApp(
        tester,
        user: ada,
        size: desktop,
        mediadb: mediadb,
        path: '/groups/g1/details',
      );
      expect(find.text('Omar'), findsOneWidget);
      expect(
        find.byTooltip('Remove Omar'),
        allowed ? findsOneWidget : findsNothing,
      );
      expect(find.byTooltip('Remove Grace Kim'), findsNothing); // the owner
    });
  }

  testWidgets('editing sends no logo when it did not change; a refusal keeps '
      'the form', (tester) async {
    final mediadb = FakeMediadb();
    await pumpApp(
      tester,
      user: ada,
      size: desktop,
      mediadb: mediadb,
      path: '/groups/g1/details/edit',
    );
    expect(
      find.descendant(
        of: field('Description'),
        matching: find.text('The Design people'),
      ),
      findsOneWidget,
    );
    await tester.enterText(field('Description'), '');
    mediadb.groupError = 'Only the project owner can edit its details';
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Only the project owner'), findsOneWidget);
    expect(field('Name'), findsOneWidget);

    mediadb.groupError = null;
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    final call = mediadb.groupCalls.lastWhere((c) => c.$1 == 'update');
    expect(call.$2, {
      'collectionid': 'g1',
      'name': 'Design',
      'collectivedescription': '',
    });
    expect(call.$3, isEmpty);
    expect(find.byType(GroupPanel), findsOneWidget);
  });
}
