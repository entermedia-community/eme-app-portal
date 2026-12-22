/// Unwraps a value the server stores as `{"en": "..."}` or as a plain
/// string, into a plain string.
String localizedText(dynamic value) {
  if (value is Map) return '${value['en'] ?? value.values.first ?? ''}';
  return '${value ?? ''}';
}

/// A `{id, name}` reference stored on a record (deploymenthost, category,
/// emeaiprofessional, owner, ...).
class RecordRef {
  final String id;
  final String name;

  const RecordRef({required this.id, required this.name});

  factory RecordRef.fromJson(dynamic json) {
    if (json is Map) {
      return RecordRef(
        id: '${json['id'] ?? ''}',
        name: _localizedName(json['name']),
      );
    }
    return RecordRef(id: '', name: '');
  }

  static String _localizedName(dynamic name) => localizedText(name);

  @override
  bool operator ==(Object other) => other is RecordRef && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => name;
}

/// Parses a single reference value that the server stores as `{id, name}`
/// or as a plain string id; null when absent or empty.
RecordRef? refOrNull(dynamic json) {
  if (json is String) {
    return json.isEmpty ? null : RecordRef(id: json, name: json);
  }
  if (json is Map && '${json['id'] ?? ''}'.isNotEmpty) {
    return RecordRef.fromJson(json);
  }
  return null;
}

List<RecordRef> refList(dynamic json) {
  if (json is List) {
    return json
        .map(RecordRef.fromJson)
        .where((r) => r.id.isNotEmpty)
        .toList();
  }
  if (json is Map && json['id'] != null) return [RecordRef.fromJson(json)];
  return const [];
}

/// One row of the `emeserver` table.
class EmeserverRecord {
  final String id;
  final String name;
  final String subtitle;
  final String serverDescription;
  final String serverMediaDbUrl;
  final String baseUrl;
  final RecordRef? hostMachine;
  final List<RecordRef> aiProfessionals;
  final RecordRef? category;
  final RecordRef? serverStatus;
  final int memberCount;
  final String statusColor;
  final String serverFunction;
  final List<String> servicesOffered;

  const EmeserverRecord({
    required this.id,
    required this.name,
    this.subtitle = '',
    this.serverDescription = '',
    this.serverMediaDbUrl = '',
    this.baseUrl = '',
    this.hostMachine,
    this.aiProfessionals = const [],
    this.category,
    this.serverStatus,
    this.memberCount = 0,
    this.statusColor = '',
    this.serverFunction = '',
    this.servicesOffered = const [],
  });

  factory EmeserverRecord.fromJson(Map<String, dynamic> json) {
    return EmeserverRecord(
      id: '${json['id'] ?? ''}',
      name: localizedText(json['name']),
      subtitle: localizedText(json['subtitle']),
      serverDescription: localizedText(json['serverdescription']),
      serverMediaDbUrl: localizedText(json['servermediadburl']),
      baseUrl: localizedText(json['baseurl']),
      hostMachine: json['hostmachine'] == null
          ? null
          : RecordRef.fromJson(json['hostmachine']),
      aiProfessionals: refList(json['emeaiprofessional']),
      category: json['servercategory'] == null
          ? null
          : RecordRef.fromJson(json['servercategory']),
      serverStatus: refOrNull(json['serverstatus']),
      memberCount: int.tryParse('${json['membercount'] ?? 0}') ?? 0,
      statusColor: localizedText(json['statuscolor']),
      serverFunction: localizedText(json['serverfunction']),
      servicesOffered: json['servicesoffered'] is List
          ? (json['servicesoffered'] as List)
                .map(localizedText)
                .where((e) => e.isNotEmpty)
                .toList()
          : const [],
    );
  }

  /// The chat interface for this server: its base URL on port 50000.
  /// Empty when no base URL is set. Any existing port or path on the
  /// base URL is dropped in favour of `:50000` at the root.
  String get chatUrl {
    final raw = baseUrl.trim();
    if (raw.isEmpty) return '';
    final withScheme = raw.contains('://') ? raw : 'https://$raw';
    final uri = Uri.tryParse(withScheme);
    if (uri == null || uri.host.isEmpty) return '';
    return '${uri.scheme}://${uri.host}:50000';
  }

  /// A server counts as associated with the emeaiprofessional table when it
  /// references an AiProfessional directly, or when it runs on a deployment
  /// host that an AiProfessional record points at.
  bool associatedWith({required Set<String> hostIdsOfProfessionals}) {
    if (aiProfessionals.isNotEmpty) return true;
    final host = hostMachine?.id;
    return host != null && hostIdsOfProfessionals.contains(host);
  }
}
