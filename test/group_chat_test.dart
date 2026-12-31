import 'dart:convert';

import 'package:eme_app_portal/features/groups/group_chat.dart';
import 'package:eme_app_portal/features/groups/group_panel.dart';
import 'package:eme_app_portal/router.dart';
import 'package:eme_app_sdk/eme_app_sdk.dart' show SocketConnectionState;
import 'package:flutter/services.dart';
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
    String path = '/groups/g1',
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
  final input = find.descendant(
    of: find.byType(GroupChatView),
    matching: find.byType(TextField),
  );

  for (final size in [phone, desktop]) {
    testWidgets('a click on a group opens its chat at ${size.width}', (
      tester,
    ) async {
      final container = await open(tester, path: '/groups', size: size);
      await tester.tap(find.text('Design'));
      await tester.pumpAndSettle();
      expect(location(container), '/groups/g1');
      expect(find.byType(GroupPanel), findsNothing);
      expect(socket.currentChannelId, 'chat-g1');

      expect(find.text('Morning all'), findsOneWidget);
      expect(find.text('Grace Kim'), findsOneWidget);
      expect(find.text('Hi Grace'), findsOneWidget);
      expect(find.text('2 members'), findsWidgets);
      expect(
        tester.getTopLeft(find.text('Morning all')).dy,
        lessThan(tester.getTopLeft(find.text('Hi Grace')).dy),
      );
      // Another channel of the group, and the server's own notes.
      expect(find.text('From a visitor'), findsNothing);
      expect(find.text('internal note'), findsNothing);
    });
  }

  testWidgets('Enter sends, Shift+Enter does not', (tester) async {
    await open(tester);
    await tester.enterText(input, '  Lunch? ');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(socket.sent, isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(socket.sent.single, containsPair('message', 'Lunch?'));
    expect(socket.sent.single, containsPair('user', 'ada'));
    expect(socket.sent.single, containsPair('channel', 'chat-g1'));
    expect(socket.sent.single, containsPair('collectionid', 'g1'));
    expect(find.text('Lunch?'), findsOneWidget);
    expect(find.text('Sending…'), findsNothing);
    expect(tester.widget<TextField>(input).controller!.text, isEmpty);
  });

  testWidgets('a message the server does not confirm can be sent again', (
    tester,
  ) async {
    socket.echo = false;
    await open(tester);
    await tester.enterText(input, 'Lost');
    await tester.tap(find.byTooltip('Send'));
    await tester.pump();
    expect(find.text('Sending…'), findsOneWidget);
    await tester.pump(const Duration(seconds: 16));
    await tester.pumpAndSettle();

    socket.echo = true;
    await tester.tap(find.text('Not sent. Try again'));
    await tester.pumpAndSettle();
    expect(socket.sent, hasLength(2));
    expect(find.text('Lost'), findsOneWidget);
    expect(find.text('Not sent. Try again'), findsNothing);
  });

  testWidgets('a message that was saved but not sent back is not failed', (
    tester,
  ) async {
    socket.echo = false;
    await open(tester);
    await tester.enterText(input, 'Saved');
    await tester.tap(find.byTooltip('Send'));
    mediadb.chatRows.add(FakeMediadb.chatRow('m9', 'ada', 'Saved', minute: 9));
    await tester.pump(const Duration(seconds: 16));
    await tester.pumpAndSettle();
    expect(find.text('Saved'), findsOneWidget);
    expect(find.text('Not sent. Try again'), findsNothing);
  });

  testWidgets('live messages show, those of other groups do not', (
    tester,
  ) async {
    await open(tester);
    Map<String, String> message(String id, String channel, String text) => {
      'messageid': id,
      'channel': channel,
      'user': 'grace',
      'message': text,
      'command': 'messagereceived',
      'messagetype': 'message',
    };
    socket
      ..receive(message('l1', 'chat-g1', 'Live one'))
      ..receive(message('l2', 'chat-g2', 'Elsewhere'));
    await tester.pumpAndSettle();
    expect(find.text('Live one'), findsOneWidget);
    expect(find.text('Elsewhere'), findsNothing);
    socket.receive({
      ...message('l1', 'chat-g1', 'Live one'),
      'command': 'messageremoved',
    });
    await tester.pumpAndSettle();
    expect(find.text('Live one'), findsNothing);
  });

  testWidgets('a lost connection blocks sending, then catches up', (
    tester,
  ) async {
    await open(tester);
    socket.setState(SocketConnectionState.reconnecting);
    await tester.pumpAndSettle();
    expect(find.text('Connecting…'), findsOneWidget);
    await tester.enterText(input, 'Keep me');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(socket.sent, isEmpty);
    expect(tester.widget<TextField>(input).controller!.text, 'Keep me');
    expect(find.text('Not connected to the chat'), findsOneWidget);

    mediadb.chatRows.add(
      FakeMediadb.chatRow('m5', 'grace', 'While away', minute: 5),
    );
    socket.setState(SocketConnectionState.connected);
    await tester.pumpAndSettle();
    expect(find.text('While away'), findsOneWidget);
    expect(find.text('Morning all'), findsOneWidget);
  });

  testWidgets('older messages load on request', (tester) async {
    mediadb.chatRows
      ..clear()
      ..addAll([
        for (var i = 0; i < 130; i++)
          {
            ...FakeMediadb.chatRow('x$i', 'grace', 'Message $i'),
            'date': DateTime.utc(2026, 3, 4, 8, i).toIso8601String(),
          },
      ]);
    await open(tester);
    expect(find.text('Message 129'), findsOneWidget);
    final list = find.descendant(
      of: find.byType(GroupChatView),
      matching: find.byType(ListView),
    );
    final older = find.text('Older messages');
    await tester.dragUntilVisible(older, list, const Offset(0, 500));
    await tester.pumpAndSettle();
    expect(find.text('Message 30'), findsOneWidget);
    await tester.tap(older);
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.text('Message 0'),
      list,
      const Offset(0, 300),
    );
    expect(older, findsNothing);
  });

  testWidgets('a choice of the assistant runs its scenario', (tester) async {
    mediadb.chatRows.add(
      FakeMediadb.chatRow(
        'm6',
        'agent',
        jsonEncode({
          'ops': [
            {'insert': 'I can help:\n'},
            {
              'insert': 'Create Goals',
              'attributes': {
                'link': '/site/find/changescenario.html',
                'data-targetdiv': 'changescenario',
                'data-channel': 'chat-g1',
                'data-currentscenario': 'team_chat_create_goals',
                'data-functionname': 'team_chat_create_goals_confirm',
              },
            },
            {
              'insert': '\n',
              'attributes': {'list': 'bullet'},
            },
          ],
        }),
        minute: 6,
      ),
    );
    await open(tester);
    expect(find.text('Assistant'), findsOneWidget);
    await tester.tap(find.text('Create Goals'));
    await tester.pumpAndSettle();
    final (link, channel, data) = socket.links.single;
    expect(link, '/services/chat/changescenario.json');
    expect(channel, 'chat-g1');
    expect(data, {
      'currentscenario': 'team_chat_create_goals',
      'functionname': 'team_chat_create_goals_confirm',
    });
  });

  testWidgets('details and other groups keep what was typed', (tester) async {
    final container = await open(tester);
    await tester.enterText(input, 'Half a thought');
    await tester.tap(find.byTooltip('Group details'));
    await tester.pumpAndSettle();
    expect(find.byType(GroupPanel), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(location(container), '/groups/g1');
    expect(find.byType(GroupPanel), findsNothing);
    expect(find.text('Half a thought'), findsOneWidget);

    await tester.tap(find.text('Sales'));
    await tester.pumpAndSettle();
    expect(find.text('No messages yet'), findsOneWidget);
    expect(find.text('Half a thought'), findsNothing);
    // Closing the first chat left the connection of this one alone.
    expect(socket.currentChannelId, 'chat-g2');
    expect(socket.isConnected, isTrue);

    await tester.tap(find.text('Design'));
    await tester.pumpAndSettle();
    expect(find.text('Half a thought'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(location(container), '/groups');
    expect(socket.isConnected, isFalse);
  });

  testWidgets('no chat for a group the user is not in', (tester) async {
    await open(tester, path: '/groups/nope');
    expect(find.text('You are not in this group'), findsOneWidget);
    expect(mediadb.groupCalls.map((c) => c.$1), isNot(contains('connectchat')));
  });
}
