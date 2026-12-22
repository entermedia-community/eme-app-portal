import 'package:flutter/foundation.dart';

const _server = String.fromEnvironment('EME_SERVER');
const _deployServer = String.fromEnvironment('DEPLOY_SERVER');
const _deployScenario = String.fromEnvironment('DEPLOY_SCENARIO');

/// Server root, e.g. https://circles.eme.world (no trailing slash).
String get emeServer =>
    _server.isNotEmpty ? _server : (kIsWeb ? Uri.base.origin : 'http://localhost:8080');

/// Root of the deployments EME server that runs the deploy scenario, e.g.
/// https://deploy.eme.world (no trailing slash). Falls back to [emeServer]
/// when not set with `--dart-define=DEPLOY_SERVER=...`.
String get deployServer =>
    _deployServer.isNotEmpty ? _deployServer : emeServer;

/// The automationscenario id the deployments server runs when a server is
/// deployed. Empty when not set with `--dart-define=DEPLOY_SCENARIO=...`;
/// the Deploy button then reports that no scenario is configured.
String get deployScenarioId => _deployScenario;
