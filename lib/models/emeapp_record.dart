import 'package:eme_app_portal/models/emeserver_record.dart';

/// One row of the `emeapp` table: an EME app deployed on one or more
/// emeserver instances. The public address of an app is the server's
/// base URL plus `/site/<slug>`, where the slug is the lowercased app
/// name with spaces and underscores turned into hyphens (Portal ->
/// /site/portal).
class EmeappRecord {
  final String id;
  final String name;
  final String description;
  final List<RecordRef> servers;

  const EmeappRecord({
    required this.id,
    required this.name,
    this.description = '',
    this.servers = const [],
  });

  factory EmeappRecord.fromJson(Map<String, dynamic> json) {
    return EmeappRecord(
      id: '${json['id'] ?? ''}',
      name: localizedText(json['name']),
      description: localizedText(json['longcaption']),
      servers: refList(json['emeserver']),
    );
  }

  /// The `/site/<slug>` path this app is deployed at on its server.
  String get path => '/site/${slug(name)}';

  /// The full public address of the app on [baseUrl] (e.g. the server's
  /// baseurl). Empty when [baseUrl] is empty.
  String urlFor(String baseUrl) {
    final base = baseUrl.trim();
    if (base.isEmpty) return '';
    final withScheme = base.contains('://') ? base : 'https://$base';
    final uri = Uri.tryParse(withScheme);
    if (uri == null || uri.host.isEmpty) return '';
    return '${uri.scheme}://${uri.host}$path';
  }

  /// Lowercased, hyphenated form of an app name, used for `/site/<slug>`.
  static String slug(String name) => name
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[\s_]+'), '-');
}