import 'dart:convert';

import 'package:eme_app_sdk/eme_app_sdk.dart';
import 'package:dio/dio.dart';

import '../config.dart';
import '../models/deploy_result.dart';

/// Minimal JSON access to the mediadb REST API (`/site/mediadb/services`).
///
/// Every request is signed with the SDK's device key via
/// [SignedTokenProvider]; on a 401 the cached signature is cleared and the
/// request retried once. Errors are surfaced to the caller, never faked.
class MediadbService {
  MediadbService({Dio? dio}) : _dio = dio ?? DioUtil.dio;

  final Dio _dio;

  String get _base => '$emeServer/site/mediadb';

  Future<Map<String, dynamic>> _headers() async {
    final headers = await SignedTokenProvider.instance.headers();
    if (headers.isEmpty) {
      throw const MediadbException(_signInAgain);
    }
    return headers;
  }

  /// Search a table. `terms` are the query term maps understood by the
  /// server (field / operation / value). Returns all rows, paging through.
  Future<List<Map<String, dynamic>>> search(
    String searchtype, {
    List<Map<String, dynamic>> terms = const [],
    int hitsPerPage = 100,
  }) async {
    return searchQuery(
      searchtype,
      query: {
        'terms': terms.isEmpty
            ? [
                {'field': 'id', 'operation': 'matches', 'value': '*'},
              ]
            : terms,
      },
      hitsPerPage: hitsPerPage,
    );
  }

  /// Runs one raw server-side search query and pages through all results.
  ///
  /// [query] is the `query` part of the search body: either
  /// `{'terms': [...]}` (terms are ANDed) or `{'orqueries': [{'terms': ...},
  /// ...]}` (each child query is ORed). [sortBy] is sent as the standard
  /// `<searchtype>sortby` parameter, e.g. `nameUp` or `clientstatusDown`.
  /// [maxHits] stops paging and truncates once that many rows are back
  /// (useful for "most recent N" feeds, which only need the first page).
  Future<List<Map<String, dynamic>>> searchQuery(
    String searchtype, {
    required Map<String, dynamic> query,
    String? sortBy,
    int hitsPerPage = 100,
    int? maxHits,
  }) async {
    final results = <Map<String, dynamic>>[];
    var page = 1;
    var pages = 1;
    while (page <= pages) {
      final body = <String, dynamic>{
        'page': '$page',
        'hitsperpage': '$hitsPerPage',
        // The server reads orqueries beside, not in, the query.
        if (query.containsKey('orqueries')) ...query else 'query': query,
        '$searchtype''sortby': ?sortBy,
      };
      final data = await _send(() async {
        final response = await _dio.post(
          '$_base/services/lists/search/$searchtype',
          data: body,
          options: Options(
            headers: await _headers(),
            contentType: Headers.jsonContentType,
          ),
        );
        return response.data;
      });
      final response = data['response'] as Map<String, dynamic>? ?? const {};
      if (response['status'] != 'ok') {
        throw MediadbException(
          'Search $searchtype failed: ${response['status']} ${response['message'] ?? ''}'.trim(),
        );
      }
      final hits = data['results'] as List<dynamic>? ?? const [];
      results.addAll(hits.map((e) => Map<String, dynamic>.from(e as Map)));
      if (maxHits != null && results.length >= maxHits) break;
      pages = int.tryParse('${response['pages'] ?? 1}') ?? 1;
      page++;
    }
    if (maxHits != null && results.length > maxHits) {
      return results.sublist(0, maxHits);
    }
    return results;
  }

  /// The username signed in on this device, read from the signature token
  /// (`{"username", ...}`). Empty when signed out.
  Future<String> currentUsername() async {
    final token = await SignedTokenProvider.instance.tokenJson();
    if (token == null) return '';
    try {
      final map = jsonDecode(token);
      if (map is Map) return '${map['username'] ?? ''}';
    } catch (_) {
      // Malformed token: treat as signed out.
    }
    return '';
  }

  /// Load one row by id. Returns null when the row does not exist.
  Future<Map<String, dynamic>?> get(String searchtype, String id) async {
    final data = await _send(() async {
      final response = await _dio.get(
        '$_base/services/lists/data/$searchtype/$id',
        options: Options(headers: await _headers()),
      );
      return response.data;
    });
    final response = data['response'] as Map<String, dynamic>? ?? const {};
    if (response['status'] == 'not found') return null;
    if (response['status'] != 'ok') {
      throw MediadbException(
        'Load $searchtype/$id failed: ${response['status']}',
      );
    }
    return Map<String, dynamic>.from(data['data'] as Map? ?? const {});
  }

  /// Save a row. When [id] does not exist the server creates a new record
  /// and answers with the real id in `response.id`.
  Future<String> put(
    String searchtype,
    String id,
    Map<String, dynamic> data,
  ) async {
    final result = await _send(() async {
      final response = await _dio.put(
        '$_base/services/lists/data/$searchtype/$id',
        data: data,
        options: Options(
          headers: await _headers(),
          contentType: Headers.jsonContentType,
        ),
      );
      return response.data;
    });
    final response = result['response'] as Map<String, dynamic>? ?? const {};
    if (response['status'] != 'ok') {
      throw MediadbException(
        'Save $searchtype/$id failed: ${response['status']} ${response['message'] ?? ''}'.trim(),
      );
    }
    return '${response['id'] ?? id}';
  }

  /// Calls `services/mailbox/<action>`: a POST when there is a [body], else a
  /// GET. The server allows for a slow mail server, so this waits longer.
  Future<Map<String, dynamic>> mailbox(
    String action, {
    Map<String, String> query = const {},
    Map<String, dynamic>? body,
    Duration timeout = const Duration(seconds: 90),
  }) async {
    final data = await _send(() async {
      final response = await _dio.request(
        '$_base/services/mailbox/$action.json',
        queryParameters: query,
        data: body,
        options: Options(
          method: body == null ? 'GET' : 'POST',
          headers: await _headers(),
          contentType: body == null ? null : Headers.jsonContentType,
          sendTimeout: body == null ? null : const Duration(minutes: 5),
          receiveTimeout: timeout,
        ),
      );
      return response.data;
    });
    final response = data is Map ? data['response'] : null;
    if (response is! Map || response['status'] != 'ok') {
      final message = response is Map ? response['message'] : null;
      throw MediadbException('${message ?? 'The mailbox is not available'}');
    }
    return Map<String, dynamic>.from(data as Map);
  }

  /// Calls `services/module/librarycollection/<action>`, which works on groups
  /// and their members. [params] are plain request parameters; [fields] are
  /// record fields to save, and [files] uploads for asset fields.
  Future<Map<String, dynamic>> collection(
    String action, {
    Map<String, String> params = const {},
    Map<String, String> fields = const {},
    Map<String, MultipartFile> files = const {},
  }) async {
    final data = await _send(() async {
      final response = await _dio.post(
        '$_base/services/module/librarycollection/$action.json',
        // In the address, because the server needs them before it reads a form.
        queryParameters: params,
        data: files.isEmpty
            ? {
                if (fields.isNotEmpty) 'field': fields.keys.toList(),
                for (final MapEntry(:key, :value) in fields.entries)
                  '$key.value': value,
              }
            // Built for every attempt: a form with files can be sent only once.
            : (FormData()
                ..fields.addAll([
                  for (final MapEntry(:key, :value) in fields.entries) ...[
                    MapEntry('field', key),
                    MapEntry('$key.value', value),
                  ],
                ])
                ..files.addAll([
                  for (final MapEntry(:key, :value) in files.entries)
                    MapEntry(key, value.clone()),
                ])),
        options: Options(
          headers: await _headers(),
          contentType: files.isEmpty
              ? Headers.formUrlEncodedContentType
              : Headers.multipartFormDataContentType,
          listFormat: ListFormat.multi, // field=name&field=...
          sendTimeout: const Duration(minutes: 2),
          receiveTimeout: const Duration(minutes: 1),
        ),
      );
      return response.data;
    });
    final response = data is Map ? data['response'] : null;
    if (response is! Map || response['status'] != 'ok') {
      final message = response is Map
          ? response['error'] ?? response['message']
          : null;
      throw MediadbException('${message ?? 'The server refused this'}');
    }
    return Map<String, dynamic>.from(data as Map);
  }

  /// Runs an automationscenario on the deployments server and waits for the
  /// finished job. The scenario runs synchronously inside the request, so
  /// this call can take a long time; the timeout is generous (10 minutes).
  ///
  /// [params] are passed to the scenario as context values (serverid,
  /// hostname, baseurl, ...). Throws [MediadbException] when the server
  /// reports an error status or the network fails.
  Future<DeployResult> runScenario({
    required String serverRoot,
    required String scenarioId,
    Map<String, String> params = const {},
  }) async {
    final data = await _send(() async {
      final response = await _dio.get(
        '$serverRoot/site/mediadb/services/automation/runscenario.json',
        queryParameters: <String, dynamic>{
          'scenarioid': scenarioId,
          ...params,
        },
        options: Options(
          headers: await _headers(),
          receiveTimeout: const Duration(minutes: 10),
          sendTimeout: const Duration(minutes: 10),
        ),
      );
      return response.data;
    });
    final response = data['response'] as Map<String, dynamic>? ?? const {};
    if (response['status'] != 'ok') {
      throw MediadbException(
        'Deploy failed: ${response['message'] ?? response['status'] ?? 'no response'}',
      );
    }
    final job = data['job'];
    if (job is! Map) {
      throw MediadbException('Deploy failed: the server sent no job report');
    }
    return DeployResult.fromJson(Map<String, dynamic>.from(job));
  }

  Future<dynamic> _send(
    Future<dynamic> Function() request, {
    bool retried = false,
  }) async {
    try {
      return await request();
    } on DioException catch (e) {
      if (e.response?.statusCode == 401 && !retried) {
        // Stale signature: forget it and retry once with a new one.
        await SignedTokenProvider.instance.clear();
        return _send(request, retried: true);
      }
      throw MediadbException(_errorMessage(e));
    }
  }

  static const _signInAgain = 'Please sign in again';

  /// What to tell the user: the server's own message when it sent one.
  static String _errorMessage(DioException e) {
    final status = e.response?.statusCode;
    if (status == null) {
      return switch (e.type) {
        DioExceptionType.connectionTimeout ||
        DioExceptionType.sendTimeout ||
        DioExceptionType.receiveTimeout =>
          'The server took too long to respond',
        _ => 'Cannot reach the server',
      };
    }
    if (status == 401) return _signInAgain;
    final body = e.response?.data;
    if (body is Map) {
      final response = body['response'];
      final message =
          body['error_description'] ??
          body['error'] ??
          (response is Map
              ? response['details'] ?? response['message'] ?? response['error']
              : null);
      if (message is String && message.isNotEmpty) return message;
    }
    return switch (status) {
      403 => 'You do not have permission to do this',
      404 => 'Not found',
      _ => 'Server error ($status)',
    };
  }
}

class MediadbException implements Exception {
  final String message;
  const MediadbException(this.message);

  @override
  String toString() => message;
}
