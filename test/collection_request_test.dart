import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:eme_app_portal/services/mediadb_service.dart';
import 'package:eme_app_sdk/eme_app_sdk.dart' show SignedTokenProvider;
import 'package:flutter_test/flutter_test.dart';

class _Signed extends SignedTokenProvider {
  @override
  Future<Map<String, String>> headers() async => {'X-token': 'signed'};
}

/// Keeps what was sent, and answers with [reply].
class _Wire implements HttpClientAdapter {
  String reply = '{"response": {"status": "ok"}}';
  late RequestOptions request;
  late String body;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancelFuture,
  ) async {
    request = options;
    body = latin1.decode([
      if (stream != null)
        await for (final part in stream) ...part,
    ]);
    return ResponseBody.fromString(
      reply,
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// How search and group requests look to the server, which reads `field` and
/// `<field>.value` parameters.
void main() {
  late _Wire wire;
  late MediadbService service;
  final signer = SignedTokenProvider.instance;

  setUp(() {
    SignedTokenProvider.instance = _Signed();
    wire = _Wire();
    service = MediadbService(dio: Dio()..httpClientAdapter = wire);
  });
  tearDown(() => SignedTokenProvider.instance = signer);

  test('without a file it is a plain form', () async {
    await service.collection(
      'update',
      params: {'collectionid': 'g1'},
      fields: {'name': 'A & B', 'collectivedescription': ''},
    );
    expect(wire.request.uri.path, endsWith('/librarycollection/update.json'));
    expect(wire.request.uri.queryParameters, {'collectionid': 'g1'});
    expect(
      wire.request.contentType,
      startsWith('application/x-www-form-urlencoded'),
    );
    expect(Uri(query: wire.body).queryParametersAll, {
      'field': ['name', 'collectivedescription'],
      'name.value': ['A & B'],
      'collectivedescription.value': [''],
    });
  });

  test('a logo is sent as the file of its field', () async {
    await service.collection(
      'create',
      fields: {'name': 'Design'},
      files: {
        'assetportrait': MultipartFile.fromBytes([1, 2], filename: 'a.png'),
      },
    );
    expect(wire.request.contentType, contains('multipart/form-data; boundary'));
    expect(wire.body, contains('name="field"\r\n\r\nname'));
    expect(wire.body, contains('name="name.value"\r\n\r\nDesign'));
    expect(wire.body, contains('name="assetportrait"; filename="a.png"'));
  });

  test('a search sends orqueries beside the query', () async {
    const terms = {
      'terms': [
        {'field': 'name', 'operation': 'startswith', 'value': 'a'},
      ],
    };
    await service.searchQuery(
      'emecontact',
      query: {
        'orqueries': [terms],
      },
      sortBy: 'nameUp',
    );
    var sent = jsonDecode(wire.body) as Map;
    expect(sent['orqueries'], [terms]);
    expect(sent.containsKey('query'), isFalse);
    expect(sent['emecontactsortby'], 'nameUp');

    await service.searchQuery('emecontact', query: terms);
    sent = jsonDecode(wire.body) as Map;
    expect(sent['query'], terms);
  });

  test("the server's own error is shown", () async {
    wire.reply = '{"response": {"status": "error", "error": "Not allowed"}}';
    await expectLater(
      service.collection('addteammember', params: {'collectionid': 'g1'}),
      throwsA(
        isA<MediadbException>().having(
          (e) => e.message,
          'message',
          'Not allowed',
        ),
      ),
    );
  });
}
