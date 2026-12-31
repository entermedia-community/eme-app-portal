import 'package:eme_app_portal/features/groups/goal_card.dart';
import 'package:eme_app_portal/models/goal.dart';
import 'package:eme_app_portal/router.dart';
import 'package:eme_app_portal/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

void main() {
  late FakeMediadb mediadb;
  late FakeChatSocket socket;
  setUp(() {
    mediadb = FakeMediadb();
    socket = FakeChatSocket();
  });

  Future<ProviderContainer> open(
    WidgetTester tester, {
    String path = '/groups/g1/goals',
    Size size = desktop,
  }) => pumpApp(
    tester,
    user: ada,
    size: size,
    mediadb: mediadb,
    chatSocket: socket,
    path: path,
  );
  String location(ProviderContainer container) =>
      container.read(routerProvider).state.uri.toString();
  Map<String, String> lastCall(String action) =>
      mediadb.groupCalls.lastWhere((c) => c.$1 == action).$2;
  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> menu(WidgetTester tester, String tooltip, String item) async {
    await tap(tester, find.byTooltip(tooltip).first);
    await tap(tester, find.text(item).last);
  }

  Future<void> choose(WidgetTester tester, String field, String option) async {
    await tap(tester, find.text(field).last);
    await tap(tester, find.text(option).last);
  }

  group('in the chat', () {
    testWidgets('a message of one line becomes a goal', (tester) async {
      await open(tester, path: '/groups/g1');
      expect(find.byType(GoalCard), findsNothing);
      // The newest message is the last in the list.
      final message = find.ancestor(
        of: find.text('Morning all'),
        matching: find.byKey(const ValueKey('m1')),
      );
      await tap(
        tester,
        find.descendant(
          of: message,
          matching: find.byTooltip('Message actions'),
        ),
      );
      await tap(tester, find.text('Flag as goal'));
      expect(lastCall('goalfrommessage'), {
        'collectionid': 'g1',
        'messageid': 'm1',
      });
      expect(find.byType(GoalCard), findsOneWidget);
      // Its name, no longer the message itself.
      expect(find.text('Morning all'), findsOneWidget);
      expect(find.text('No tasks added yet.'), findsOneWidget);
      expect(find.byTooltip('Message actions'), findsOneWidget);
    });

    testWidgets('the lines after the first become its tasks', (tester) async {
      mediadb.chatRows.add(
        FakeMediadb.chatRow('m5', 'ada', 'Trip\nBook a room\nPack', minute: 5),
      );
      await open(tester, path: '/groups/g1');
      await tap(tester, find.byTooltip('Message actions').first);
      await tap(tester, find.text('Flag as goal'));
      expect(find.text('Trip'), findsOneWidget);
      expect(find.text('Book a room'), findsOneWidget);
      expect(find.text('Pack'), findsOneWidget);
      expect(find.text('Requested'), findsNWidgets(2));
    });

    testWidgets('priority actions are a task for every line', (tester) async {
      mediadb.chatRows.add(
        FakeMediadb.chatRow(
          'm5',
          'ada',
          'Today\nCall Omar\nSend it',
          minute: 5,
        ),
      );
      await open(tester, path: '/groups/g1');
      await tap(tester, find.byTooltip('Message actions').first);
      await tap(tester, find.text('Make priority actions'));
      expect(lastCall('goalfrommessage')['agenda'], 'true');
      expect(find.text('Agenda'), findsOneWidget);
      expect(find.text('Today'), findsWidgets);
      expect(find.text('Call Omar'), findsOneWidget);
      expect(find.text('Send it'), findsOneWidget);
      expect(find.text('On Agenda'), findsNWidgets(2));
    });

    testWidgets('a reload shows and removes the goals of others', (
      tester,
    ) async {
      await open(tester, path: '/groups/g1');
      for (final type in ['message', 'status']) {
        mediadb.goals.add(FakeMediadb.goal('p3', 'By Grace', message: 'm1'));
        final reload = {
          'messageid': 'm1',
          'channel': 'chat-g1',
          'user': 'grace',
          'message': 'Morning all',
          'command': 'messagereload',
          'messagetype': type,
        };
        socket.receive(reload);
        await tester.pumpAndSettle();
        expect(find.text('By Grace'), findsOneWidget);
        expect(find.text('Morning all'), findsNothing);

        mediadb.goals.removeWhere((g) => g['id'] == 'p3');
        socket.receive(reload);
        await tester.pumpAndSettle();
        expect(find.byType(GoalCard), findsNothing);
        expect(find.text('Morning all'), findsOneWidget);
      }
    });

    testWidgets('a deleted goal gives the message back', (tester) async {
      mediadb.goals.add(FakeMediadb.goal('p3', 'From chat', message: 'm1'));
      final container = await open(tester, path: '/groups/g1');
      await menu(tester, 'Goal actions', 'Edit goal');
      expect(location(container), '/groups/g1/goal/p3/edit');
      await tap(tester, find.byTooltip('Close').last);
      expect(location(container), '/groups/g1');

      await menu(tester, 'Goal actions', 'Delete goal');
      await tap(tester, find.text('Cancel'));
      expect(find.text('From chat'), findsOneWidget);
      await menu(tester, 'Goal actions', 'Delete goal');
      await tap(tester, find.widgetWithText(FilledButton, 'Delete'));
      expect(lastCall('deletegoal')['goalid'], 'p3');
      expect(find.text('Morning all'), findsOneWidget);
    });

    testWidgets('an error of the server shows', (tester) async {
      await open(tester, path: '/groups/g1');
      await tap(tester, find.byTooltip('Message actions').first);
      mediadb.groupError = 'No text in it';
      await tap(tester, find.text('Flag as goal'));
      expect(find.text('Could not make a goal: No text in it'), findsOneWidget);
      expect(find.byType(GoalCard), findsNothing);
    });

    testWidgets('people who are not on the team only read', (tester) async {
      mediadb
        ..canEditGoals = false
        ..goals.add(
          FakeMediadb.goal(
            'p3',
            'From chat',
            message: 'm1',
            tasks: [FakeMediadb.task('t3', 'A task')],
          ),
        );
      await open(tester, path: '/groups/g1');
      expect(find.text('A task'), findsOneWidget);
      for (final tooltip in [
        'Message actions',
        'Goal actions',
        'Task actions',
        'Resolve task',
      ]) {
        expect(find.byTooltip(tooltip), findsNothing);
      }
      expect(find.text('Add task'), findsNothing);
      expect(find.text('Resolve goal'), findsNothing);
      await tap(tester, find.byTooltip('Goals'));
      expect(find.text('Launch the site'), findsOneWidget);
      expect(find.text('New goal'), findsNothing);
    });
  });

  group('Goals page', () {
    for (final size in [phone, desktop]) {
      testWidgets('open and completed goals at ${size.width}', (tester) async {
        final container = await open(tester, path: '/groups/g1', size: size);
        await tap(tester, find.byTooltip('Goals'));
        expect(location(container), '/groups/g1/goals');
        expect(find.text('Launch the site'), findsOneWidget);
        expect(find.text('Old plan'), findsNothing);
        await tap(tester, find.text('Completed'));
        expect(find.text('Launch the site'), findsNothing);
        expect(find.text('Old plan'), findsOneWidget);
        // Done: nothing to add or resolve.
        expect(find.text('Add task'), findsNothing);
        expect(find.text('Resolve goal'), findsNothing);
        await tap(
          tester,
          find
              .byTooltip(size == phone ? 'Back to the chat' : 'Close')
              .hitTestable(),
        );
        expect(location(container), '/groups/g1');
        expect(find.text('Hi Grace'), findsOneWidget);
      });
    }

    testWidgets('a new goal, with a due date', (tester) async {
      final container = await open(tester);
      await tap(tester, find.text('New goal'));
      await tap(tester, find.text('Create goal'));
      expect(find.text('Name is required'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Name'),
        'Hire someone',
      );
      await tap(tester, find.text('Due date'));
      await tap(tester, find.text('OK'));
      await tap(tester, find.text('Create goal'));
      final now = DateTime.now();
      String two(int n) => '$n'.padLeft(2, '0');
      expect(lastCall('savegoal'), {
        'collectionid': 'g1',
        'name': 'Hire someone',
        'details': '',
        'ticketlevel': '1',
        'projectstatus': 'open',
        'deliverydate': '${now.year}-${two(now.month)}-${two(now.day)}',
      });
      expect(location(container), '/groups/g1/goals');
      expect(find.text('Hire someone'), findsOneWidget);
      expect(find.textContaining('Due on'), findsOneWidget);
    });

    testWidgets('edit and resolve a goal', (tester) async {
      mediadb.goals.first['dueday'] = '2020-01-31';
      await open(tester);
      expect(find.text('Overdue since Jan 31, 2020'), findsOneWidget);
      await menu(tester, 'Goal actions', 'Edit goal');
      await tap(tester, find.byTooltip('Clear the date'));
      await choose(tester, 'Not Started', 'In Progress');
      await tap(tester, find.text('Save changes'));
      expect(lastCall('savegoal'), containsPair('goalid', 'p1'));
      expect(lastCall('savegoal'), containsPair('deliverydate', ''));
      expect(lastCall('savegoal'), containsPair('projectstatus', 'inprogress'));
      // Still open.
      expect(find.text('Launch the site'), findsOneWidget);
      expect(find.textContaining('Overdue'), findsNothing);

      await tap(tester, find.text('Resolve goal'));
      expect(find.text('No open goals'), findsOneWidget);
      await tap(tester, find.text('Completed'));
      expect(find.text('Launch the site'), findsOneWidget);
    });

    testWidgets('add, edit, resolve and delete a task', (tester) async {
      await open(tester);
      await tap(tester, find.text('Add task'));
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Task'),
        'Pick a font',
      );
      await tap(tester, find.widgetWithText(FilledButton, 'Add task').last);
      expect(lastCall('savetask'), {
        'collectionid': 'g1',
        'goalid': 'p1',
        'comment': 'Pick a font',
        'taskstatus': '0',
        'completedby': 'ada',
      });
      expect(find.text('Pick a font'), findsOneWidget);

      await menu(tester, 'Task actions', 'Edit task');
      await choose(tester, 'Ada Jones', 'Grace Kim');
      await tap(tester, find.text('Save changes'));
      expect(lastCall('savetask'), containsPair('taskid', 't1'));
      expect(lastCall('savetask'), containsPair('completedby', 'grace'));
      expect(find.text('Grace Kim'), findsOneWidget);

      await tap(tester, find.byTooltip('Resolve task').first);
      // Only the status, so the rest stays as it is.
      expect(lastCall('savetask'), {
        'collectionid': 'g1',
        'goalid': 'p1',
        'taskid': 't1',
        'taskstatus': '3',
      });
      expect(find.byTooltip('Resolve task'), findsOneWidget);

      await menu(tester, 'Task actions', 'Delete task');
      await tap(tester, find.widgetWithText(FilledButton, 'Delete'));
      expect(find.text('Write the copy'), findsNothing);
      expect(find.text('Pick a font'), findsOneWidget);
    });

    testWidgets('roles of a task and their actions', (tester) async {
      await open(tester);
      await menu(tester, 'Task actions', 'Assign role');
      await tap(tester, find.widgetWithText(FilledButton, 'Assign role'));
      expect(find.text('Choose a role'), findsOneWidget);
      await choose(tester, 'Role', 'Writer');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Note'),
        'Short please',
      );
      await tap(tester, find.widgetWithText(FilledButton, 'Assign role'));
      expect(lastCall('savetaskrole'), {
        'collectionid': 'g1',
        'taskid': 't1',
        'collectiverole': 'write',
        'add': 'true',
        'roleuserid': '',
        'name': 'Short please',
      });
      expect(find.text('Writer\nShort please'), findsOneWidget);
      // Nobody has it, so there is nobody to count for.
      expect(find.text('0'), findsNothing);

      await menu(tester, 'Role actions', 'Edit role');
      await choose(tester, 'Nobody', 'Grace Kim');
      await tap(tester, find.text('Save changes'));
      expect(find.text('Writer · Grace Kim\nShort please'), findsOneWidget);

      await tap(tester, find.byTooltip('Add an action for Grace Kim'));
      expect(lastCall('addtaskaction'), {
        'collectionid': 'g1',
        'taskid': 't1',
        'collectiverole': 'write',
        'roleuserid': 'grace',
      });
      expect(find.text('1'), findsOneWidget);

      await menu(tester, 'Role actions', 'Remove role');
      await tap(tester, find.widgetWithText(FilledButton, 'Remove'));
      expect(lastCall('deletetaskrole')['roleuserid'], 'grace');
      expect(find.textContaining('Writer'), findsNothing);
    });

    testWidgets('a link to a completed goal works, to a deleted one says so', (
      tester,
    ) async {
      final container = await open(
        tester,
        path: '/groups/g1/goals/goal/p2/edit',
      );
      expect(find.text('Old plan'), findsOneWidget);
      container.read(routerProvider).go('/groups/g1/goals/goal/nope/edit');
      await tester.pumpAndSettle();
      expect(find.text('This is no longer here'), findsOneWidget);
    });

    testWidgets('more goals than one page', (tester) async {
      for (var i = 0; i < 60; i++) {
        mediadb.goals.add(FakeMediadb.goal('x$i', 'Extra $i'));
      }
      await open(tester);
      final list = find.byType(Scrollable).last;
      await tester.scrollUntilVisible(
        find.text('More goals'),
        600,
        scrollable: list,
      );
      await tap(tester, find.text('More goals'));
      await tester.scrollUntilVisible(
        find.text('Extra 59'),
        600,
        scrollable: list,
      );
      expect(find.text('More goals'), findsNothing);
    });

    testWidgets('a failed load can be tried again', (tester) async {
      final container = await open(tester, path: '/groups/g1');
      mediadb.groupError = 'Down';
      container.read(routerProvider).go('/groups/g1/goals');
      await tester.pumpAndSettle();
      expect(find.text('Could not load the goals'), findsOneWidget);
      mediadb.groupError = null;
      await tap(tester, find.text('Retry'));
      expect(find.text('Launch the site'), findsOneWidget);
    });
  });

  group('colors', () {
    testWidgets('the border tells the priority', (tester) async {
      mediadb.goals
        ..clear()
        ..addAll([
          for (final level in ['1', '2', '3'])
            FakeMediadb.goal('l$level', 'Level $level', level: level),
        ]);
      await open(tester);
      for (final (level, color) in [
        ('1', const Color(0xFF4BACFF)), // blue
        ('2', const Color(0xFFFFC509)), // yellow
        ('3', const Color(0xFFBDBDBD)), // gray
      ]) {
        final card = tester.widget<Card>(
          find.descendant(
            of: find.widgetWithText(GoalCard, 'Level $level'),
            matching: find.byType(Card),
          ),
        );
        expect((card.shape! as RoundedRectangleBorder).side.color, color);
      }
    });

    testWidgets('only a role of the user is red', (tester) async {
      Map<String, dynamic> role(String person, String name) => {
        'collectiverole': {'id': 'write', 'name': 'Writer'},
        'roleuserid': {'id': person, 'name': name},
        'actioncount': 0,
      };
      final task = FakeMediadb.task('t9', 'Shared');
      (task['roles'] as List).addAll(<Map<String, dynamic>>[
        role('ada', 'Ada Jones'),
        role('grace', 'Grace Kim'),
      ]);
      mediadb.goals
        ..clear()
        ..add(FakeMediadb.goal('p9', 'Roles', tasks: [task]));
      await open(tester);
      Finder filled(String text, Color color) => find.ancestor(
        of: find.text(text),
        matching: find.byWidgetPredicate(
          (w) => w is Material && w.color == color,
        ),
      );
      const colors = GoalColors.light;
      expect(filled('Writer · Ada Jones', colors.myRole.fill), findsOneWidget);
      expect(filled('Writer · Grace Kim', colors.role.fill), findsOneWidget);
      expect(filled('Writer · Grace Kim', colors.myRole.fill), findsNothing);
    });

    test('text is readable in both themes', () {
      double contrast(Color a, Color b) {
        final x = a.computeLuminance() + 0.05;
        final y = b.computeLuminance() + 0.05;
        return x > y ? x / y : y / x;
      }

      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        final c = theme.extension<GoalColors>()!;
        final fills = [
          for (final level in ['1', '2', '3', null]) c.surface(level).fill,
          c.surface(null, done: true).fill,
          c.task,
        ];
        final pairs = [
          for (final fill in fills) ...[
            (theme.colorScheme.onSurface, fill),
            (theme.colorScheme.onSurfaceVariant, fill),
          ],
          for (final role in [c.role, c.myRole, c.myDoneRole]) ...[
            (role.text, role.fill),
            (role.text, role.action),
          ],
          c.due,
          c.add,
          c.resolve,
          (c.check, c.task),
        ];
        for (final (text, fill) in pairs) {
          expect(
            contrast(text, fill),
            greaterThanOrEqualTo(4.5),
            reason: '${theme.brightness}: $text on $fill',
          );
        }
      }
    });
  });

  test('text from the website is shown as plain text', () {
    String name(Object value) => Goal.fromJson({'id': '1', 'name': value}).name;
    expect(name({'en': 'Plan'}), 'Plan');
    expect(
      name('{"ops":[{"insert":"Call "},{"insert":"Omar\\n"}]}'),
      'Call Omar',
    );
    expect(name('<p>A &amp; B</p><p>C</p>'), 'A & B\nC');
    expect(name('[draft] 2 < 3'), '[draft] 2 < 3');
    expect(name(r'$50 budget'), r'$50 budget');
  });
}
