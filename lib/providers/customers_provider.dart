import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/activity_record.dart';
import '../models/emeserver_record.dart';
import '../models/newclient_record.dart';
import 'portal_provider.dart';

/// How the client list is sorted, mapped to the server's `<searchtype>sortby`
/// parameter.
enum CustomerSort {
  nameAsc('Name (A-Z)', 'nameUp'),
  nameDesc('Name (Z-A)', 'nameDown'),
  statusAsc('Status (A-Z)', 'clientstatusUp'),
  statusDesc('Status (Z-A)', 'clientstatusDown');

  const CustomerSort(this.label, this.sortBy);

  final String label;
  final String sortBy;
}

/// The AiProfessional picklist used by the customers page to filter and
/// assign clients.
class CustomersData {
  final List<RecordRef> professionals;

  const CustomersData({required this.professionals});
}

class CustomersDataNotifier extends AsyncNotifier<CustomersData> {
  @override
  Future<CustomersData> build() async {
    final service = ref.read(mediadbServiceProvider);
    final professionalsJson = await service.search('emeaiprofessional');
    return CustomersData(
      professionals: professionalsJson.map(RecordRef.fromJson).toList(),
    );
  }

  /// Assigns (or clears, when [professionalId] is null) the
  /// emeaiprofessional field on one client, then refreshes the lists.
  Future<void> assignProfessional(
    String clientId,
    String? professionalId,
  ) async {
    final service = ref.read(mediadbServiceProvider);
    await service.put('emnewclient', clientId, {
      'emeaiprofessional':
          professionalId == null ? null : {'id': professionalId},
    });
    ref.invalidateSelf();
    ref.invalidate(clientSearchProvider);
  }
}

final customersDataProvider =
    AsyncNotifierProvider<CustomersDataNotifier, CustomersData>(
      CustomersDataNotifier.new,
    );

/// The current customers-page query: free text matched against name, email
/// and note, an optional AiProfessional filter and a sort order.
class ClientQuery {
  final String text;
  final String? professionalId;
  final CustomerSort sort;

  const ClientQuery({
    this.text = '',
    this.professionalId,
    this.sort = CustomerSort.nameAsc,
  });

  ClientQuery copyWith({
    String? text,
    String? professionalId,
    CustomerSort? sort,
  }) {
    return ClientQuery(
      text: text ?? this.text,
      professionalId: professionalId ?? this.professionalId,
      sort: sort ?? this.sort,
    );
  }

  /// The server-side search body. Text is matched with `orqueries` (one
  /// child per field, ORed together); the AiProfessional filter cannot be
  /// ANDed into an OR query on this API, so it is applied client-side in
  /// [ClientSearchNotifier.build] instead.
  Map<String, dynamic> toQuery() {
    final q = text.trim();
    if (q.isEmpty) {
      return const {
        'terms': [
          {'field': 'id', 'operation': 'matches', 'value': '*'},
        ],
      };
    }
    final lower = q.toLowerCase();
    return {
      'orqueries': [
        for (final field in const ['name', 'email', 'longcaption'])
          {
            'terms': [
              {'field': field, 'operation': 'contains', 'value': lower},
            ],
          },
      ],
    };
  }
}

/// Server-side searched client list for the customers page. Re-runs the
/// mediadb search REST API whenever [clientQueryProvider] changes.
class ClientSearchNotifier extends AsyncNotifier<List<NewClientRecord>> {
  @override
  Future<List<NewClientRecord>> build() async {
    final query = ref.watch(clientQueryProvider);
    final service = ref.read(mediadbServiceProvider);
    final json = await service.searchQuery(
      'emnewclient',
      query: query.toQuery(),
      sortBy: query.sort.sortBy,
      hitsPerPage: 200,
    );
    final clients = json.map(NewClientRecord.fromJson).toList();
    // The AiProfessional filter is applied here: the search API cannot
    // AND it into an ORed text query.
    if (query.professionalId == null) return clients;
    return clients
        .where((c) => c.aiProfessional?.id == query.professionalId)
        .toList();
  }
}

final clientQueryProvider =
    NotifierProvider<ClientQueryNotifier, ClientQuery>(ClientQueryNotifier.new);

class ClientQueryNotifier extends Notifier<ClientQuery> {
  @override
  ClientQuery build() => const ClientQuery();

  void setText(String text) => state = state.copyWith(text: text);

  void setProfessional(String? professionalId) =>
      state = state.copyWith(professionalId: professionalId);

  void setSort(CustomerSort sort) => state = state.copyWith(sort: sort);
}

final clientSearchProvider =
    AsyncNotifierProvider<ClientSearchNotifier, List<NewClientRecord>>(
      ClientSearchNotifier.new,
    );

/// The activity rows of one client: entityactivityhistory rows with
/// moduleid emnewclient and entityid the client id, newest first. Keyed by
/// client id, so the detail dialog can watch it per open client.
class ClientActivityNotifier extends AsyncNotifier<List<ActivityRecord>> {
  ClientActivityNotifier(this.clientId);

  /// The client whose activity rows this notifier holds.
  final String clientId;

  @override
  Future<List<ActivityRecord>> build() async {
    final service = ref.read(mediadbServiceProvider);
    final json = await service.searchQuery(
      'entityactivityhistory',
      query: {
        'terms': [
          {'field': 'moduleid', 'operation': 'exact', 'value': 'emnewclient'},
          {'field': 'entityid', 'operation': 'exact', 'value': clientId},
        ],
      },
      sortBy: 'dateDown',
      hitsPerPage: 200,
    );
    return json.map(ActivityRecord.fromJson).toList();
  }

  /// Logs one activity on the client and refreshes both this client's
  /// activity list and the clients list (the status may change).
  ///
  /// [operation] is stored verbatim (entitysaved, note, call, ...); the
  /// server fills in the date and resolves the signed-in user. Logging an
  /// activity also marks the client Active, matching the recency rule the
  /// clientstatus backfill uses (activity within the last 18 months).
  Future<void> addActivity({
    required String operation,
    required String details,
  }) async {
    final service = ref.read(mediadbServiceProvider);
    final username = await service.currentUsername();
    await service.put('entityactivityhistory', 'new', {
      'moduleid': {'id': 'emnewclient'},
      'entityid': clientId,
      'operation': operation,
      if (username.isNotEmpty) 'user': {'id': username},
      'historydetails': details,
    });
    await service.put('emnewclient', clientId, {'clientstatus': 'Active'});
    ref.invalidateSelf();
    ref.invalidate(clientSearchProvider);
  }
}

final clientActivityProvider = AsyncNotifierProvider.family<
    ClientActivityNotifier, List<ActivityRecord>, String>(
  ClientActivityNotifier.new,
);

/// One recent activity on the dashboard, with the client it belongs to
/// resolved. The client is null when its row no longer exists.
class RecentActivity {
  final ActivityRecord activity;
  final NewClientRecord? client;

  const RecentActivity({required this.activity, this.client});
}

/// The most recent activity rows across all clients (entityactivityhistory,
/// newest first, 20 rows), each paired with its client record so the
/// dashboard can show client names and open the client dialog.
class RecentActivityNotifier extends AsyncNotifier<List<RecentActivity>> {
  @override
  Future<List<RecentActivity>> build() async {
    final service = ref.read(mediadbServiceProvider);
    final rows = await service.searchQuery(
      'entityactivityhistory',
      query: {
        'terms': [
          {'field': 'moduleid', 'operation': 'exact', 'value': 'emnewclient'},
        ],
      },
      sortBy: 'dateDown',
      hitsPerPage: 20,
      maxHits: 20,
    );
    final activities = rows.map(ActivityRecord.fromJson).toList();

    // Resolve the client for each activity in as few requests as possible:
    // a single search of all clients, mapped by id.
    final clientRows = await service.searchQuery(
      'emnewclient',
      query: {
        'terms': [
          {'field': 'id', 'operation': 'matches', 'value': '*'},
        ],
      },
      hitsPerPage: 500,
    );
    final clientsById = <String, NewClientRecord>{};
    for (final row in clientRows) {
      final client = NewClientRecord.fromJson(row);
      if (client.id.isNotEmpty) clientsById[client.id] = client;
    }

    return [
      for (final activity in activities)
        RecentActivity(activity: activity, client: clientsById[activity.entityId]),
    ];
  }
}

final recentActivityProvider =
    AsyncNotifierProvider<RecentActivityNotifier, List<RecentActivity>>(
  RecentActivityNotifier.new,
);
