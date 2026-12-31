import 'package:eme_app_portal/router.dart';
import 'package:eme_app_portal/widgets/form_dialog.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

void main() {
  for (final (path, title) in const [
    ('/servers', 'New server'),
    ('/customers', 'New contact'),
    ('/groups', 'New group'),
  ]) {
    testWidgets('$title is a dialog, and fills a small window', (tester) async {
      final container = await pumpApp(
        tester,
        user: ada,
        size: desktop,
        mediadb: FakeMediadb(),
        path: '$path/new',
      );
      final frame = find.byType(FormFrame);
      final size = tester.getSize(frame);
      expect(size.width, 640);
      expect(size.height, lessThanOrEqualTo(desktop.height - 48));
      expect(find.byType(NavigationRail), findsOneWidget); // still behind it

      // What was typed survives a resize.
      await tester.enterText(find.byType(TextFormField).first, 'Typed');
      tester.view.physicalSize = const Size(400, 800);
      await tester.pumpAndSettle();
      expect(tester.getRect(frame), const Rect.fromLTWH(0, 0, 400, 800));
      expect(find.text('Typed'), findsOneWidget);
      tester.view.physicalSize = desktop;
      await tester.pumpAndSettle();

      // Outside, Escape and the close button all ask first.
      for (final (how, close) in [
        ('outside', () => tester.tapAt(const Offset(10, 10))),
        ('Escape', () => tester.sendKeyEvent(LogicalKeyboardKey.escape)),
        ('button', () => tester.tap(find.byType(CloseButton))),
      ]) {
        await close();
        await tester.pumpAndSettle();
        expect(find.text('Discard changes?'), findsOneWidget, reason: how);
        await tester.tap(find.text('Keep editing'));
        await tester.pumpAndSettle();
        expect(find.text('Typed'), findsOneWidget);
      }
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(frame, findsNothing);
      expect(container.read(routerProvider).state.uri.toString(), path);
    });
  }

  testWidgets('Escape closes a form opened with its button', (tester) async {
    await pumpApp(
      tester,
      user: ada,
      size: desktop,
      mediadb: FakeMediadb(),
      path: '/groups',
    );
    await tester.tap(find.text('New group'));
    await tester.pumpAndSettle();
    expect(find.byType(FormFrame), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(FormFrame), findsNothing);
  });

  testWidgets('a short form is a low dialog; a tap in it keeps it open', (
    tester,
  ) async {
    await pumpApp(
      tester,
      user: ada,
      size: desktop,
      mediadb: FakeMediadb(),
      path: '/groups/new',
    );
    final frame = find.byType(FormFrame);
    expect(tester.getSize(frame).height, lessThan(600));
    await tester.tapAt(tester.getTopLeft(frame) + const Offset(300, 70));
    await tester.pumpAndSettle();
    expect(frame, findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(frame, findsNothing);
  });

  testWidgets('an email slides up into the bottom left corner', (tester) async {
    final container = await pumpApp(
      tester,
      user: ada,
      size: desktop,
      mediadb: FakeMediadb()..mailConnected = true,
      path: '/mailbox',
    );
    await tester.tap(find.text('Compose'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    final frame = find.byType(FormFrame);
    final moving = tester.getRect(frame);
    await tester.pumpAndSettle();
    final rect = tester.getRect(frame);
    expect(moving.top, greaterThan(rect.top));
    expect(moving.left, rect.left);
    expect(rect.left, 24);
    expect(rect.width, 560);
    expect(rect.bottom, desktop.height);
    expect(rect.top, greaterThanOrEqualTo(24));

    // A message is in the footer and leaves the buttons free.
    ScaffoldMessenger.of(tester.element(frame))
        .showSnackBar(const SnackBar(content: Text('Could not send')));
    await tester.pumpAndSettle();
    final message = tester.getRect(
      find
          .ancestor(
            of: find.text('Could not send'),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(message.left, greaterThan(rect.left));
    final send = tester.getRect(find.widgetWithText(FilledButton, 'Send'));
    expect(message.right, lessThan(send.left));
    expect(
      message.top,
      greaterThan(tester.getRect(find.text('Attach files')).bottom),
    );

    // What was typed survives a small window, which it fills.
    await tester.enterText(find.byType(TextFormField).last, 'Typed');
    tester.view.physicalSize = const Size(400, 800);
    await tester.pumpAndSettle();
    expect(tester.getRect(frame), const Rect.fromLTWH(0, 0, 400, 800));
    expect(find.text('Typed'), findsOneWidget);
    tester.view.physicalSize = desktop;
    await tester.pumpAndSettle();

    await tester.tapAt(const Offset(1100, 300));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(frame, findsNothing);
    expect(container.read(routerProvider).state.uri.toString(), '/mailbox');
  });
}
