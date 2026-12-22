import 'package:flutter/foundation.dart';

const _server = String.fromEnvironment('EME_SERVER');

/// Server root, e.g. https://circles.eme.world (no trailing slash).
String get emeServer =>
    _server.isNotEmpty ? _server : (kIsWeb ? Uri.base.origin : 'http://localhost:8080');
