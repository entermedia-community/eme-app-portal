import 'package:eme_app_sdk/eme_app_sdk.dart' show currentUserProvider;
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

  /// The first AiProfessional the signed-in user owns; new contacts are
  /// assigned to it.
  final RecordRef? ownProfessional;

  const CustomersData({required this.professionals, this.ownProfessional});
}

class CustomersDataNotifier extends AsyncNotifier<CustomersData> {
  @override
  Future<CustomersData> build() async {
    final service = ref.watch(mediadbServiceProvider);
    final professionalsJson = await service.search('emeaiprofessional');
    final username = ref.read(currentUserProvider)?.username;
    final own = professionalsJson
        .where((row) => refOrNull(row['owner'])?.id == username)
        .firstOrNull;
    return CustomersData(
      professionals: professionalsJson.map(RecordRef.fromJson).toList(),
      ownProfessional: username == null ? null : refOrNull(own),
    );
  }

  /// Creates a contact from its field values, owned by the signed-in user, and
  /// refreshes the lists.
  /// Returns the new contact's id.
  Future<String> createContact(Map<String, dynamic> data) async {
    final username = ref.read(currentUserProvider)?.username;
    final id = await ref.read(mediadbServiceProvider).put('emecontact', 'new', {
      ...data,
      if (username != null) 'owner': {'id': username},
    });
    ref.invalidate(clientSearchProvider);
    ref.invalidate(allClientsProvider);
    return id;
  }

  /// Assigns (or clears, when [professionalId] is null) the
  /// emeaiprofessional field on one client, then refreshes the lists.
  Future<void> assignProfessional(String clientId, String? professionalId) =>
      updateContact(clientId, {
        'emeaiprofessional': professionalId == null
            ? null
            : {'id': professionalId},
      });

  /// Saves the given fields of a contact, then refreshes the lists. The server
  /// merges: a field that is left out keeps its value.
  Future<void> updateContact(String clientId, Map<String, dynamic> data) async {
    await ref.read(mediadbServiceProvider).put('emecontact', clientId, data);
    ref.invalidate(clientSearchProvider);
    ref.invalidate(clientProvider(clientId));
    ref.invalidate(allClientsProvider);
  }
}

final customersDataProvider =
    AsyncNotifierProvider<CustomersDataNotifier, CustomersData>(
      CustomersDataNotifier.new,
    );

/// The current customers-page query: free text matched against name, email
/// and note, a sort order, and optional filters. A null filter means "all";
/// an empty [status] means clients without a status.
class ClientQuery {
  final String text;
  final String? professionalId;
  final String? status;
  final CustomerSort sort;

  const ClientQuery({
    this.text = '',
    this.professionalId,
    this.status,
    this.sort = CustomerSort.nameAsc,
  });

  /// The filters are applied here and not on the server: the search API
  /// cannot AND them into an ORed text query.
  bool matches(NewClientRecord client) =>
      (professionalId == null || client.aiProfessional?.id == professionalId) &&
      (status == null || client.clientStatus == status);

  /// The server-side search body. Text is matched with `orqueries` (one
  /// child per field, ORed together).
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
        // On names, contains misses words that start with a capital; startswith
        // finds the start of any word.
        for (final (field, operation) in const [
          ('name', 'startswith'),
          ('name', 'contains'),
          ('email', 'contains'),
          ('longcaption', 'contains'),
        ])
          {
            'terms': [
              {'field': field, 'operation': operation, 'value': lower},
            ],
          },
      ],
    };
  }
}

/// Clients found by the server for the text and sort order of
/// [clientQueryProvider], before its filters. Disposed with the page, so
/// another user never sees these rows.
class ClientSearchNotifier extends AsyncNotifier<List<NewClientRecord>> {
  @override
  Future<List<NewClientRecord>> build() async {
    ref.watch(clientQueryProvider.select((q) => (q.text, q.sort)));
    final query = ref.read(clientQueryProvider);
    final service = ref.watch(mediadbServiceProvider);
    final json = await service.searchQuery(
      'emecontact',
      query: query.toQuery(),
      sortBy: query.sort.sortBy,
      hitsPerPage: 200,
    );
    return json.map(NewClientRecord.fromJson).toList();
  }
}

final clientQueryProvider = NotifierProvider<ClientQueryNotifier, ClientQuery>(
  ClientQueryNotifier.new,
);

class ClientQueryNotifier extends Notifier<ClientQuery> {
  /// Changes when the search text is replaced from outside the search box.
  int searchGeneration = 0;

  @override
  ClientQuery build() {
    ref.watch(mediadbServiceProvider); // starts empty for another user
    return const ClientQuery();
  }

  void setText(String text) => state = ClientQuery(
    text: text,
    professionalId: state.professionalId,
    status: state.status,
    sort: state.sort,
  );

  void setProfessional(String? professionalId) => state = ClientQuery(
    text: state.text,
    professionalId: professionalId,
    status: state.status,
    sort: state.sort,
  );

  void setStatus(String? status) => state = ClientQuery(
    text: state.text,
    professionalId: state.professionalId,
    status: status,
    sort: state.sort,
  );

  void setSort(CustomerSort sort) => state = ClientQuery(
    text: state.text,
    professionalId: state.professionalId,
    status: state.status,
    sort: sort,
  );

  /// Shows exactly the clients with this status.
  void showStatus(String status) {
    searchGeneration++;
    state = ClientQuery(status: status);
  }
}

final clientSearchProvider =
    AsyncNotifierProvider.autoDispose<
      ClientSearchNotifier,
      List<NewClientRecord>
    >(ClientSearchNotifier.new);

/// One client by id, for a link to a client the list does not contain. Null
/// when it does not exist.
final clientProvider = FutureProvider.autoDispose
    .family<NewClientRecord?, String>((ref, id) async {
      final rows = await ref
          .watch(mediadbServiceProvider)
          .searchQuery(
            'emecontact',
            query: {
              'terms': [
                {'field': 'id', 'operation': 'exact', 'value': id},
              ],
            },
            maxHits: 1,
          );
      return rows.map(NewClientRecord.fromJson).firstOrNull;
    });

/// Every client by id, for the dashboard's counts and names.
final allClientsProvider = FutureProvider<Map<String, NewClientRecord>>((
  ref,
) async {
  final rows = await ref
      .watch(mediadbServiceProvider)
      .search('emecontact', hitsPerPage: 500);
  return {
    for (final client in rows.map(NewClientRecord.fromJson)) client.id: client,
  };
});

/// The activity rows of one client: entityactivityhistory rows with
/// moduleid emecontact and entityid the client id, newest first. Keyed by
/// client id, so the detail dialog can watch it per open client.
class ClientActivityNotifier extends AsyncNotifier<List<ActivityRecord>> {
  ClientActivityNotifier(this.clientId);

  /// The client whose activity rows this notifier holds.
  final String clientId;

  @override
  Future<List<ActivityRecord>> build() async {
    final service = ref.watch(mediadbServiceProvider);
    final json = await service.searchQuery(
      'entityactivityhistory',
      query: {
        'terms': [
          {'field': 'moduleid', 'operation': 'exact', 'value': 'emecontact'},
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
      'moduleid': {'id': 'emecontact'},
      'entityid': clientId,
      'operation': operation,
      if (username.isNotEmpty) 'user': {'id': username},
      'historydetails': details,
    });
    await service.put('emecontact', clientId, {'clientstatus': 'Active'});
    ref.invalidateSelf();
    ref.invalidate(clientSearchProvider);
    ref.invalidate(clientProvider(clientId));
    ref.invalidate(allClientsProvider);
    ref.invalidate(recentActivityProvider);
  }
}

final clientActivityProvider =
    AsyncNotifierProvider.family<
      ClientActivityNotifier,
      List<ActivityRecord>,
      String
    >(ClientActivityNotifier.new);

/// The 20 most recent activity rows across all clients, newest first.
final recentActivityProvider = FutureProvider<List<ActivityRecord>>((
  ref,
) async {
  final rows = await ref
      .watch(mediadbServiceProvider)
      .searchQuery(
        'entityactivityhistory',
        query: {
          'terms': [
            {'field': 'moduleid', 'operation': 'exact', 'value': 'emecontact'},
          ],
        },
        sortBy: 'dateDown',
        hitsPerPage: 20,
        maxHits: 20,
      );
  return rows.map(ActivityRecord.fromJson).toList();
});
