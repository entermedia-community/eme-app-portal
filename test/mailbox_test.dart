import 'dart:async';

import 'package:eme_app_portal/core/ph.dart';
import 'package:eme_app_portal/core/picked_file.dart';
import 'package:eme_app_portal/features/mailbox/compose_window.dart';
import 'package:eme_app_portal/features/mailbox/connect_mail_form.dart';
import 'package:eme_app_portal/features/mailbox/mailbox_nav.dart';
import 'package:eme_app_portal/features/mailbox/message_view.dart';
import 'package:eme_app_portal/features/shell/app_shell.dart';
import 'package:eme_app_portal/providers/compose_provider.dart';
import 'package:eme_app_portal/router.dart';
import 'package:eme_app_portal/services/mediadb_service.dart';
import 'package:eme_app_sdk/eme_app_sdk.dart' show authProvider;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

void main() {
  Finder inSidebar(String text) =>
      find.descendant(of: find.byType(MailboxNav), matching: find.text(text));
  String location(ProviderContainer container) =>
      container.read(routerProvider).state.uri.toString();

  testWidgets('sidebar contact, its emails, the body', (tester) async {
    final mediadb = FakeMediadb()..mailConnected = true;
    final container = await pumpApp(
      tester,
      user: ada,
      size: desktop,
      mediadb: mediadb,
    );
    expect(inSidebar('Mailbox'), findsOneWidget);
    expect(inSidebar('Alder Group'), findsOneWidget);
    expect(inSidebar('2'), findsOneWidget);
    expect(inSidebar('Cedar Works'), findsOneWidget); // read, but recent
    expect(inSidebar('0'), findsNothing);
    // No mail yet: below the ones with mail.
    double y(String name) => tester.getTopLeft(inSidebar(name)).dy;
    expect(y('Cedar Works'), lessThan(y('Bright Harbor')));
    expect(y('Bright Harbor'), lessThan(y('Dune Records')));

    await tester.tap(inSidebar('Alder Group'));
    await tester.pumpAndSettle();
    expect(location(container), '/mailbox/c1');
    expect(find.text('Contract'), findsOneWidget);
    expect(find.text('Thanks'), findsNothing); // another contact's

    await tester.tap(find.text('Question about the quote'));
    await tester.pumpAndSettle();
    expect(location(container), '/mailbox/c1/in.1.3');
    expect(find.textContaining('explain', findRichText: true), findsOneWidget);
    expect(find.text('Images in this email are not shown.'), findsOneWidget);
    expect(find.text('quote.pdf'), findsOneWidget);
    // Opening it marked it as read.
    expect(inSidebar('1'), findsOneWidget);
  });

  testWidgets('many contacts scroll below the title', (tester) async {
    final mediadb = FakeMediadb()..mailConnected = true;
    for (var i = 0; i < 40; i++) {
      mediadb.tables['emecontact']!.add({'id': 'x$i', 'name': 'Person $i'});
      mediadb.mails.add({...mediadb.mails.last, 'contactid': 'x$i'});
    }
    final container = await pumpApp(
      tester,
      user: ada,
      size: desktop,
      mediadb: mediadb,
    );
    expect(inSidebar('Person 39'), findsNothing);
    final top = tester.getTopLeft(inSidebar('Mailbox'));
    await tester.scrollUntilVisible(
      inSidebar('Person 39'),
      200,
      scrollable: find.descendant(
        of: find.byType(MailboxNav),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(inSidebar('Mailbox')), top);
    await tester.tap(inSidebar('Person 39'));
    await tester.pumpAndSettle();
    expect(location(container), '/mailbox/x39');
  });

  testWidgets('without addresses the sidebar says so', (tester) async {
    final mediadb = FakeMediadb()..mailConnected = true;
    mediadb.mails.clear();
    for (final contact in mediadb.tables['emecontact']!) {
      contact['email'] = '';
    }
    final container = await pumpApp(
      tester,
      user: ada,
      size: desktop,
      mediadb: mediadb,
    );
    expect(inSidebar('No contacts with an email address'), findsOneWidget);
    await tester.tap(inSidebar('Mailbox'));
    await tester.pumpAndSettle();
    expect(location(container), '/mailbox');
  });

  testWidgets('the sidebar loads the mail again', (tester) async {
    final mediadb = FakeMediadb()..mailConnected = true;
    final container = await pumpApp(
      tester,
      user: ada,
      size: desktop,
      mediadb: mediadb,
    );
    int loads() => mediadb.mailCalls.where((c) => c.$1 == 'inbox').length;
    final before = loads();
    final page = location(container);
    final button = find.byTooltip('Refresh mailbox');
    expect(
      tester.getCenter(button).dx,
      greaterThan(tester.getTopRight(inSidebar('Mailbox')).dx),
    );
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(loads(), before + 1);
    expect(location(container), page);
  });

  testWidgets('the sidebar shows where you are', (tester) async {
    await pumpApp(
      tester,
      user: ada,
      size: desktop,
      mediadb: FakeMediadb()..mailConnected = true,
      path: '/mailbox/c1',
    );
    ListTile tile(String text) => tester.widget(
      find.ancestor(of: inSidebar(text), matching: find.byType(ListTile)),
    );
    expect(tile('Alder Group').selected, isTrue);
    expect(tile('Cedar Works').selected, isFalse);
    expect(inSidebar('Recent mail'), findsNothing);
    expect(inSidebar('No contacts with an email address'), findsNothing);
    for (final section in ['Dashboard', 'Servers', 'Contacts', 'Groups']) {
      final row = find.ancestor(
        of: find.descendant(
          of: find.byKey(navigationKey),
          matching: find.text(section),
        ),
        matching: find.byType(ListTile),
      );
      expect(tester.widget<ListTile>(row).selected, isFalse);
    }
  });

  testWidgets('phone: list, email, reply', (tester) async {
    final mediadb = FakeMediadb()..mailConnected = true;
    await pumpApp(tester, user: ada, mediadb: mediadb);
    await tester.tap(
      find.descendant(
        of: find.byKey(navigationKey),
        matching: find.text('Mailbox'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Unread'), findsOneWidget);
    await tester.tap(find.text('Contract'));
    await tester.pumpAndSettle();
    expect(find.text('Plain body'), findsOneWidget);

    await tester.tap(find.text('Reply'));
    await tester.pumpAndSettle();
    expect(find.text('Reply to office@example.com'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Looks good');
    await tester.pump();
    await tester.ensureVisible(find.text('Send'));
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(find.text('Reply sent'), findsOneWidget);
    expect(mediadb.mailCalls.where((c) => c.$1 == 'reply').single.$2, {
      'id': 'in.1.2',
      'text': 'Looks good',
    });

    await tester.tap(find.byTooltip('Back to the list'));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsNothing);
    expect(find.text('You'), findsOneWidget);
    expect(find.text('Re: Contract'), findsOneWidget);
  });

  testWidgets('a failed reply keeps the text, leaving asks', (tester) async {
    final mediadb = FakeMediadb()..mailConnected = true;
    final container = await pumpApp(
      tester,
      user: ada,
      size: desktop,
      mediadb: mediadb,
      path: '/mailbox/c1/in.1.2',
    );
    await tester.tap(find.text('Reply'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'My draft');
    await tester.pump();
    mediadb.mailError = 'Mail server down';
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(
      find.text('Could not send the reply: Mail server down'),
      findsOneWidget,
    );
    expect(find.text('My draft'), findsOneWidget);
    mediadb.mailError = null;

    for (final leave in [
      () => tester.tap(find.text('Question about the quote')),
      () => tester.tap(inSidebar('Mailbox')),
    ]) {
      await leave();
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsOneWidget);
      await tester.tap(find.text('Keep editing'));
      await tester.pumpAndSettle();
      expect(location(container), '/mailbox/c1/in.1.2');
      expect(find.text('My draft'), findsOneWidget);
    }
    await tester.tap(inSidebar('Mailbox'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Discard'));
    await tester.pumpAndSettle();
    expect(find.byType(MessageView), findsNothing);
  });

  testWidgets('connecting reports a refused password, then shows mail', (
    tester,
  ) async {
    final mediadb = FakeMediadb();
    await pumpApp(tester, user: ada, size: desktop, mediadb: mediadb);
    await tester.tap(inSidebar('Connect email'));
    await tester.pumpAndSettle();
    expect(find.byType(ConnectMailForm), findsOneWidget);
    expect(find.text('ada@example.com'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Mail password'),
      'secret',
    );
    mediadb.mailError = 'Wrong password';
    await tester.tap(find.text('Connect'));
    await tester.pumpAndSettle();
    expect(find.text('Wrong password'), findsOneWidget);

    mediadb.mailError = null;
    await tester.tap(find.text('Connect'));
    await tester.pumpAndSettle();
    expect(find.byType(ConnectMailForm), findsNothing);
    expect(inSidebar('Alder Group'), findsOneWidget);
    expect(mediadb.mailCalls.lastWhere((c) => c.$1 == 'connect').$2, {
      'email': 'ada@example.com',
      'password': 'secret',
    });
  });

  testWidgets('new mail shows up by itself; a failure stops the logins', (
    tester,
  ) async {
    final mediadb = FakeMediadb()..mailConnected = true;
    await pumpApp(tester, user: ada, size: desktop, mediadb: mediadb);
    mediadb.mails.last['unread'] = true;
    await tester.pump(const Duration(seconds: 61));
    await tester.pumpAndSettle();
    expect(inSidebar('Cedar Works'), findsOneWidget);

    mediadb.mailError = 'Wrong password';
    await tester.pump(const Duration(seconds: 61));
    await tester.pumpAndSettle();
    expect(inSidebar('Mail unavailable'), findsOneWidget);
    final calls = mediadb.mailCalls.length;
    await tester.pump(const Duration(minutes: 10));
    expect(mediadb.mailCalls.length, calls);
  });

  testWidgets('the account is edited, also when its mail cannot be loaded', (
    tester,
  ) async {
    final mediadb = FakeMediadb()
      ..mailConnected = true
      ..mailError = 'Wrong password'
      ..mailAccount = {
        'email': 'ada@example.com',
        'username': 'ada1',
        'imapserver': 'imap.a.com',
        'imapsecurity': 'ssl',
        'smtpserver': 'smtp.a.com',
        'smtpsecurity': 'starttls',
      };
    final container = await pumpApp(
      tester,
      user: ada,
      size: desktop,
      mediadb: mediadb,
      path: '/mailbox',
    );
    mediadb.mailError = null;
    await tester.tap(find.byTooltip('Mail account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit account'));
    await tester.pumpAndSettle();
    expect(location(container), '/mailbox/account');
    expect(find.text('imap.a.com'), findsOneWidget);
    expect(find.text('STARTTLS (port 587)'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'User name'), 'ada2');
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();

    Future<void> save() async {
      await tester.ensureVisible(find.text('Save changes'));
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
    }

    mediadb.mailError = 'Refused';
    await save();
    expect(find.text('Refused'), findsOneWidget);
    expect(find.text('ada2'), findsOneWidget);

    mediadb.mailError = null;
    await save();
    expect(mediadb.mailCalls.lastWhere((c) => c.$1 == 'connect').$2, {
      'email': 'ada@example.com',
      'password': '',
      'imapserver': 'imap.a.com',
      'imapsecurity': 'ssl',
      'smtpserver': 'smtp.a.com',
      'smtpsecurity': 'starttls',
      'username': 'ada2',
    });
    expect(find.text('Mail account saved'), findsOneWidget);
    expect(find.byType(ConnectMailForm), findsNothing);
    expect(location(container), '/mailbox');
    expect(inSidebar('Alder Group'), findsOneWidget);
  });

  testWidgets('an email is composed to a contact', (tester) async {
    final mediadb = FakeMediadb()..mailConnected = true;
    final container = await pumpApp(
      tester,
      user: ada,
      size: desktop,
      mediadb: mediadb,
      path: '/mailbox',
    );
    Finder field(String label) => find.widgetWithText(TextFormField, label);
    Future<void> send() async {
      await tester.tap(find.text('Send'));
      await tester.pumpAndSettle();
    }

    await tester.tap(find.text('Compose'));
    await tester.pumpAndSettle();
    expect(location(container), '/mailbox');
    await tester.enterText(field('To'), 'stranger@example.com');
    await send();
    expect(find.text('Choose a contact with an email address'), findsOneWidget);
    expect(find.text('Write a message first'), findsOneWidget);

    await tester.enterText(field('To'), 'dune');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dune Records <office@dune.example.com>'));
    await tester.pumpAndSettle();
    await tester.enterText(field('Subject'), 'Hello');
    await tester.enterText(field('Message'), 'First mail');
    mediadb.mailError = 'Mail server down';
    await send();
    expect(find.text('Could not send: Mail server down'), findsOneWidget);
    expect(find.text('First mail'), findsOneWidget);

    mediadb.mailError = null;
    await send();
    expect(mediadb.mailCalls.lastWhere((c) => c.$1 == 'send').$2, {
      'to': 'office@dune.example.com',
      'subject': 'Hello',
      'text': 'First mail',
    });
    expect(find.text('Email sent'), findsOneWidget);
    expect(location(container), '/mailbox');
    await tester.tap(inSidebar('Dune Records'));
    await tester.pumpAndSettle();
    expect(find.text('Hello'), findsOneWidget);
  });

  testWidgets('sent mail that is not saved says so; the address can be typed', (
    tester,
  ) async {
    final mediadb = FakeMediadb()
      ..mailConnected = true
      ..savesSent = false;
    await pumpApp(tester, user: ada, mediadb: mediadb, path: '/mailbox');
    await tester.tap(find.text('Compose'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'To'),
      'Office@Dune.example.com',
    );
    await tester.enterText(find.widgetWithText(TextFormField, 'Message'), 'Hi');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(find.text('Email sent'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(
      find.text('It could not be saved in your sent mail'),
      findsOneWidget,
    );
  });

  testWidgets("a contact's mail composes to that contact", (tester) async {
    final mediadb = FakeMediadb()..mailConnected = true;
    final container = await pumpApp(
      tester,
      user: ada,
      size: desktop,
      mediadb: mediadb,
      path: '/mailbox/c4',
    );
    await tester.tap(find.byTooltip('Compose'));
    await tester.pumpAndSettle();
    expect(find.text('Dune Records <office@dune.example.com>'), findsOneWidget);
    // Filled in by the app, so nothing to discard.
    await tester.tap(find.byTooltip('Close draft'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('New email'), findsNothing);

    await tester.tap(find.byTooltip('Compose'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Subject'), 'Yo');
    await tester.enterText(find.widgetWithText(TextFormField, 'Message'), 'Hi');
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(mediadb.mailCalls.lastWhere((c) => c.$1 == 'send').$2, {
      'to': 'office@dune.example.com',
      'subject': 'Yo',
      'text': 'Hi',
    });
    // Back at the contact, with the new email.
    expect(location(container), '/mailbox/c4');
    expect(find.text('Yo'), findsOneWidget);
  });

  Future<void> press(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('a draft stays open while browsing, and can be minimized', (
    tester,
  ) async {
    final container = await pumpApp(
      tester,
      user: ada,
      size: desktop,
      mediadb: FakeMediadb()..mailConnected = true,
      path: '/mailbox',
    );
    await press(tester, find.text('Compose'));
    final window = find
        .ancestor(
          of: find.byTooltip('Close draft'),
          matching: find.byType(FractionalTranslation),
        )
        .first;
    // Bottom right.
    final rect = tester.getRect(window);
    expect(rect.right, desktop.width - 24);
    expect(rect.width, 560);
    expect(rect.bottom, desktop.height);

    final message = find.widgetWithText(TextFormField, 'Message');
    await tester.enterText(message, 'Half a sentence');
    await tester.enterText(find.widgetWithText(TextFormField, 'Subject'), 'Yo');
    // Other pages, without a question.
    await press(tester, inSidebar('Alder Group'));
    expect(location(container), '/mailbox/c1');
    await press(tester, find.byTooltip('Minimize'));
    expect(find.text('Half a sentence'), findsNothing);
    expect(find.text('Yo'), findsOneWidget); // the bar
    expect(tester.getSize(window).height, lessThan(60));
    await press(tester, find.text('Question about the quote'));
    expect(find.text('quote.pdf'), findsOneWidget);
    await press(tester, find.byIcon(Ph.database));
    expect(location(container), '/servers');
    expect(find.text('Discard changes?'), findsNothing);

    await press(tester, find.byTooltip('Open draft'));
    expect(find.text('Half a sentence'), findsOneWidget);
    // Escape in a field puts it away, it does not throw it away.
    await press(tester, message);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Open draft'), findsOneWidget);

    // What was typed survives a small window, which it fills when open.
    await press(tester, find.text('Yo'));
    tester.view.physicalSize = const Size(400, 800);
    await tester.pumpAndSettle();
    expect(tester.getRect(window), const Rect.fromLTWH(0, 0, 400, 800));
    expect(find.text('Half a sentence'), findsOneWidget);
    await press(tester, find.byTooltip('Minimize'));
    // Above the navigation, which still works.
    expect(
      tester.getRect(window).bottom,
      lessThanOrEqualTo(tester.getTopLeft(find.byKey(navigationKey)).dy),
    );
    await press(
      tester,
      find.descendant(
        of: find.byKey(navigationKey),
        matching: find.text('Contacts'),
      ),
    );
    expect(location(container), '/customers');

    await press(tester, find.byTooltip('Close draft'));
    expect(find.text('Discard your draft?'), findsOneWidget);
    await press(tester, find.text('Keep editing'));
    expect(find.text('Yo'), findsOneWidget);
    await press(tester, find.byTooltip('Close draft'));
    await press(tester, find.text('Discard'));
    expect(find.text('Yo'), findsNothing);
  });

  testWidgets('composing again shows the draft, or asks to replace it', (
    tester,
  ) async {
    final container = await pumpApp(
      tester,
      user: ada,
      size: const Size(1600, 900),
      mediadb: FakeMediadb()..mailConnected = true,
      path: '/mailbox/c4',
    );
    final to = find.text('Dune Records <office@dune.example.com>');
    await press(tester, find.byTooltip('Compose'));
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Message'),
      'Draft',
    );
    await press(tester, find.byTooltip('Minimize'));
    await press(tester, find.byTooltip('Compose')); // the same contact
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Draft'), findsOneWidget);

    container.read(routerProvider).go('/mailbox/c1');
    await tester.pumpAndSettle();
    await press(tester, find.byTooltip('Compose'));
    expect(find.text('Discard your draft?'), findsOneWidget);
    await press(tester, find.text('Keep editing'));
    expect(find.text('Draft'), findsOneWidget);
    expect(to, findsOneWidget);
    await press(tester, find.byTooltip('Compose'));
    await press(tester, find.text('Discard'));
    expect(find.text('Draft'), findsNothing);
    expect(to, findsNothing);
    expect(find.text('Alder Group <office@alder.example.com>'), findsOneWidget);
  });

  testWidgets('a failed send opens the minimized draft; signing out ends it', (
    tester,
  ) async {
    final mediadb = _SlowSend()..mailConnected = true;
    final container = await pumpApp(
      tester,
      user: ada,
      size: desktop,
      mediadb: mediadb,
      path: '/mailbox/c4',
    );
    await press(tester, find.byTooltip('Compose'));
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Message'),
      'Draft',
    );
    await tester.tap(find.text('Send'));
    await tester.pump();
    await tester.tap(find.byTooltip('Minimize'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      tester
          .widget<IconButton>(
            find.ancestor(
              of: find.byTooltip('Close draft'),
              matching: find.byType(IconButton),
            ),
          )
          .onPressed,
      isNull,
    );
    mediadb.sending.completeError(MediadbException('Mail server down'));
    await tester.pumpAndSettle();
    final error = find.text('Could not send: Mail server down');
    expect(error, findsOneWidget);
    // The buttons to press next stay free.
    final bar = tester.getRect(
      find.ancestor(of: error, matching: find.byType(Material)).first,
    );
    final send = tester.getRect(find.widgetWithText(FilledButton, 'Send'));
    expect(bar.right, lessThan(send.left));

    await container.read(authProvider.notifier).logout();
    await tester.pumpAndSettle();
    expect(container.read(composeProvider), isNull);
    expect(find.text('Draft'), findsNothing);
  });

  for (final size in const [Size(360, 640), Size(800, 700), desktop]) {
    testWidgets('compose fits ${size.width.toInt()}px', (tester) async {
      await pumpApp(
        tester,
        user: ada,
        size: size,
        mediadb: FakeMediadb()..mailConnected = true,
        path: '/mailbox/c1',
      );
      await press(tester, find.byTooltip('Compose'));
      expect(
        find.text('Alder Group <office@alder.example.com>'),
        findsOneWidget,
      );
      await press(tester, find.byTooltip('Minimize'));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('cc and attachments are chosen, removed and sent', (
    tester,
  ) async {
    final mediadb = FakeMediadb()..mailConnected = true;
    var picked = <PickedFile>[];
    PickedFile file(String name, int size) => PickedFile(
      name: name,
      size: size,
      read: () async => Uint8List.fromList([1, 2, 3]),
    );
    await pumpApp(
      tester,
      user: ada,
      size: desktop,
      mediadb: mediadb,
      path: '/mailbox',
      overrides: [filePickerProvider.overrideWithValue(() async => picked)],
    );
    await press(tester, find.text('Compose'));
    Finder field(String label) => find.widgetWithText(TextFormField, label);
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> cc(String text, String option) async {
      await tester.enterText(field('Cc'), text);
      await tester.pumpAndSettle();
      await tap(find.text(option));
    }

    await tester.enterText(field('To'), 'office@dune.example.com');
    await cc('alder', 'Alder Group <office@alder.example.com>');
    // Ready for the next one, without a list in the way.
    expect(find.text('Cedar Works <office@cedar.example.com>'), findsNothing);
    await cc('bright', 'Bright Harbor <office@bright.example.com>');
    expect(find.byType(InputChip), findsNWidgets(2));
    await tap(find.byTooltip('Remove Alder Group <office@alder.example.com>'));
    expect(find.byType(InputChip), findsOneWidget);

    await tester.enterText(field('Cc'), 'stranger@example.com');
    await tester.enterText(field('Message'), 'See attached');
    await tap(find.text('Send'));
    expect(find.text('Choose a contact with an email address'), findsOneWidget);
    // A typed address counts, and the recipient does not get it twice.
    await tester.enterText(field('Cc'), 'office@cedar.example.com');
    await tester.pumpAndSettle();

    picked = [file('film.mov', 16 * 1024 * 1024)];
    await tap(find.text('Attach files'));
    expect(
      find.descendant(
        of: find.byType(ComposeWindow),
        matching: find.textContaining('Attachments can be 15.0 MB'),
      ),
      findsOneWidget,
    );
    picked = [file('quote.pdf', 3), file('old.pdf', 3)];
    await tap(find.text('Attach files'));
    expect(find.text('quote.pdf (3 B)'), findsOneWidget);
    await tap(find.byTooltip('Remove old.pdf'));

    await tap(find.text('Send'));
    expect(mediadb.mailCalls.lastWhere((c) => c.$1 == 'send').$2, {
      'to': 'office@dune.example.com',
      'subject': '',
      'text': 'See attached',
      'cc': ['office@bright.example.com', 'office@cedar.example.com'],
      'attachments': [
        {'name': 'quote.pdf', 'content': 'AQID'},
      ],
    });
    expect(find.text('Email sent'), findsOneWidget);
  });

  testWidgets('disconnecting asks first', (tester) async {
    final mediadb = FakeMediadb()..mailConnected = true;
    await pumpApp(
      tester,
      user: ada,
      size: desktop,
      mediadb: mediadb,
      path: '/mailbox',
    );
    await tester.tap(find.byTooltip('Mail account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Disconnect ada@example.com'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Disconnect'));
    await tester.pumpAndSettle();
    expect(find.byType(ConnectMailForm), findsOneWidget);
    expect(inSidebar('Alder Group'), findsNothing);
  });

  for (final size in const [Size(360, 640), desktop]) {
    testWidgets('own mail servers are sent, at ${size.width.toInt()}px', (
      tester,
    ) async {
      final mediadb = FakeMediadb();
      await pumpApp(
        tester,
        user: ada,
        size: size,
        mediadb: mediadb,
        path: '/mailbox',
      );
      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      Finder field(String label) => find.widgetWithText(TextField, label);
      Map<String, dynamic> sent() =>
          mediadb.mailCalls.lastWhere((c) => c.$1 == 'connect').$2;

      await tester.enterText(field('Mail password'), 'secret');
      mediadb.mailError = 'Refused';
      await tap(find.text('Connect'));
      expect(find.text('Refused'), findsOneWidget);
      expect(sent(), {'email': 'ada@example.com', 'password': 'secret'});

      await tap(find.text('Enter the mail servers myself'));
      await tester.enterText(field('Incoming server (IMAP)'), ' imap.a.com ');
      await tester.enterText(field('Outgoing server (SMTP)'), 'smtp.a.com');
      await tap(find.text('SSL/TLS (port 465)'));
      await tap(find.text('STARTTLS (port 587)').last);
      mediadb.mailError = null;
      await tap(find.text('Connect'));
      expect(sent(), {
        'email': 'ada@example.com',
        'password': 'secret',
        'imapserver': 'imap.a.com',
        'imapsecurity': 'ssl',
        'smtpserver': 'smtp.a.com',
        'smtpsecurity': 'starttls',
      });
      expect(find.text('Enter the mail servers myself'), findsNothing);
    });
  }
}

/// Sending waits for [sending].
class _SlowSend extends FakeMediadb {
  final sending = Completer<Map<String, dynamic>>();

  @override
  Future<Map<String, dynamic>> mailbox(
    String action, {
    Map<String, String> query = const {},
    Map<String, dynamic>? body,
    Duration timeout = Duration.zero,
  }) => action == 'send'
      ? sending.future
      : super.mailbox(action, query: query, body: body, timeout: timeout);
}
