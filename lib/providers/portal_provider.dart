import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../config.dart';
import '../models/deploy_result.dart';
import '../models/emeapp_record.dart';
import '../models/emeserver_record.dart';
import '../services/mediadb_service.dart';

final mediadbServiceProvider = Provider<MediadbService>((ref) {
  return MediadbService();
});

/// Everything the Servers page needs: the emeserver rows, the AiProfessional
/// rows they must be associated with, and the picklists for the server form
/// (deployment hosts, AiProfessionals and server statuses).
class PortalData {
  final List<EmeserverRecord> servers;
  final List<RecordRef> professionals;

  /// Deployment host ids that at least one AiProfessional record points at.
  final Set<String> professionalHostIds;
  final List<RecordRef> deploymentHosts;

  /// The serverstatus list (Requested, Created, Paying, Expired, Deleted).
  final List<RecordRef> serverStatuses;

  /// All emeapp rows, shown on the servers page per connected server.
  final List<EmeappRecord> apps;

  const PortalData({
    required this.servers,
    required this.professionals,
    required this.professionalHostIds,
    required this.deploymentHosts,
    required this.serverStatuses,
    required this.apps,
  });

  /// Servers associated with the emeaiprofessional table: those that
  /// reference an AiProfessional directly, or run on a deployment host an
  /// AiProfessional record points at.
  List<EmeserverRecord> get associatedServers => servers
      .where((s) => s.associatedWith(hostIdsOfProfessionals: professionalHostIds))
      .toList();

  /// Apps connected to [server] through their emeserver field.
  List<EmeappRecord> appsForServer(EmeserverRecord server) => apps
      .where((a) => a.servers.any((s) => s.id == server.id))
      .toList();
}

class PortalDataNotifier extends AsyncNotifier<PortalData> {
  @override
  Future<PortalData> build() async {
    final service = ref.read(mediadbServiceProvider);
    final serversJson = await service.search('emeserver');
    final professionalJson = await service.search('emeaiprofessional');
    final hostsJson = await service.search('deploymenthost');
    final statusJson = await service.search('serverstatus');
    final appsJson = await service.search('emeapp');

    final hostIds = <String>{};
    for (final row in professionalJson) {
      final host = row['deploymenthost'];
      if (host is Map && '${host['id'] ?? ''}'.isNotEmpty) {
        hostIds.add('${host['id']}');
      }
    }

    return PortalData(
      servers: serversJson.map(EmeserverRecord.fromJson).toList(),
      professionals: professionalJson.map(RecordRef.fromJson).toList(),
      professionalHostIds: hostIds,
      deploymentHosts: hostsJson.map(RecordRef.fromJson).toList(),
      serverStatuses: statusJson.map(RecordRef.fromJson).toList(),
      apps: appsJson.map(EmeappRecord.fromJson).toList(),
    );
  }

  /// Create a new emeserver record ([id] null) or update the existing
  /// record [id], then refresh the list.
  Future<void> saveServer({String? id, required Map<String, dynamic> data}) async {
    final service = ref.read(mediadbServiceProvider);
    await service.put('emeserver', id ?? 'new', data);
    ref.invalidateSelf();
  }

  /// Create a new emeapp record ([id] null) or update the existing record
  /// [id], then refresh the list.
  Future<void> saveApp({String? id, required Map<String, dynamic> data}) async {
    final service = ref.read(mediadbServiceProvider);
    await service.put('emeapp', id ?? 'new', data);
    ref.invalidateSelf();
  }
}

final portalDataProvider =
    AsyncNotifierProvider<PortalDataNotifier, PortalData>(
      PortalDataNotifier.new,
    );

/// One server's deploy run: in flight, or finished with a result or an
/// error message. Nothing set means the server was not (re)deployed yet.
class DeployState {
  final bool running;
  final DeployResult? result;
  final String? error;

  const DeployState({this.running = false, this.result, this.error});
}

/// Runs the deploy scenario for one server (keyed by emeserver id) on the
/// deployments server and keeps the finished job, or the error, in state.
class DeployNotifier extends StateNotifier<DeployState> {
  DeployNotifier(this._ref) : super(const DeployState());

  final Ref _ref;

  /// Deploys [server]: runs the configured automationscenario on the
  /// deployments server with the server's id, name, host tag and base URL
  /// as context values, and waits for the finished job.
  Future<void> deploy(EmeserverRecord server) async {
    if (state.running) return;
    final scenarioId = deployScenarioId;
    if (scenarioId.isEmpty) {
      state = const DeployState(
        error: 'No deploy scenario configured (DEPLOY_SCENARIO).',
      );
      return;
    }
    state = const DeployState(running: true);
    try {
      final result = await _ref.read(mediadbServiceProvider).runScenario(
        serverRoot: deployServer,
        scenarioId: scenarioId,
        params: {
          'serverid': server.id,
          'servername': server.name,
          if (server.hostMachine != null) 'hostname': server.hostMachine!.name,
          if (server.baseUrl.isNotEmpty) 'baseurl': server.baseUrl,
        },
      );
      state = DeployState(result: result);
    } catch (e) {
      state = DeployState(error: '$e');
    }
  }

  /// Forgets the last result or error (the "dismiss" action on the card).
  void clear() => state = const DeployState();
}

/// Deploy state per emeserver id.
final deployProvider = StateNotifierProvider.family<
  DeployNotifier,
  DeployState,
  String
>((ref, serverId) => DeployNotifier(ref));
