// Opens a URL in a new browser tab.
//
// The real implementation uses `package:web`, which cannot be imported on
// the VM (widget tests), so the non-web build falls back to a no-op stub.
export 'open_link_stub.dart'
    if (dart.library.js_interop) 'open_link_web.dart';