import 'package:web/web.dart' as web;

/// Opens [url] in a new browser tab, which gets no access to this one.
void openInNewTab(String url) => web.window.open(url, '_blank', 'noopener');