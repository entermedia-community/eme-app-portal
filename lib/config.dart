import 'package:eme_app_sdk/eme_app_sdk.dart' show OpenI;
import 'package:flutter/foundation.dart';

const appTitle = 'Portal';

const _server = String.fromEnvironment('EME_SERVER');
const _deployServer = String.fromEnvironment('DEPLOY_SERVER');
const _deployScenario = String.fromEnvironment('DEPLOY_SCENARIO');

/// Server root, e.g. https://circles.eme.world (no trailing slash). A published
/// web app is served by its own EME server, so there it is the address of the
/// page; `flutter run` serves the page itself and uses the local server.
String get emeServer => _server.isNotEmpty
    ? _server
    : (kIsWeb && !kDebugMode ? Uri.base.origin : 'http://localhost:8080');

/// Points the SDK, which signs in and signs requests, at [emeServer].
Future<void> initSdk() => OpenI().initialize({
  'mediadb': '$emeServer/site/mediadb',
  'siteroot': emeServer,
  'catalogid': 'site/catalog',
});

/// Root of the deployments EME server that runs the deploy scenario, e.g.
/// https://deploy.eme.world (no trailing slash). Falls back to [emeServer]
/// when not set with `--dart-define=DEPLOY_SERVER=...`.
String get deployServer =>
    _deployServer.isNotEmpty ? _deployServer : emeServer;

/// The automationscenario id the deployments server runs when a server is
/// deployed. Empty when not set with `--dart-define=DEPLOY_SCENARIO=...`;
/// the Deploy button then reports that no scenario is configured.
String get deployScenarioId => _deployScenario;
