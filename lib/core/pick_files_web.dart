import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'picked_file.dart';

/// Opens the browser's file dialog; empty when it is cancelled.
Future<List<PickedFile>> pickFiles() {
  final done = Completer<List<PickedFile>>();
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..multiple = true
    ..style.display = 'none';

  void finish() {
    if (done.isCompleted) return;
    final files = input.files;
    done.complete([
      for (var i = 0; i < (files?.length ?? 0); i++) _picked(files!.item(i)!),
    ]);
    input.remove();
  }

  input
    ..onchange = ((web.Event _) => finish()).toJS
    ..oncancel = ((web.Event _) => finish()).toJS;
  // Safari only reports the choice of an input that is in the page.
  web.document.body!.append(input);
  input.click();
  return done.future;
}

PickedFile _picked(web.File file) => PickedFile(
  name: file.name,
  size: file.size,
  read: () async => (await file.arrayBuffer().toDart).toDart.asUint8List(),
);
