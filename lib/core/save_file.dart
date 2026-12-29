// Saves bytes as a file on the user's device; a no-op outside the browser.
export 'save_file_stub.dart' if (dart.library.js_interop) 'save_file_web.dart';
