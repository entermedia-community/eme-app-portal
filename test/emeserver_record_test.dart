import 'package:eme_app_portal/models/emeserver_record.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('EmeserverRecord.fromJson', () {
    test('parses a full row', () {
      final record = EmeserverRecord.fromJson({
        'id': 'AaKfDs7XwC_PN3wuaW4-',
        'name': {'en': 'Circles'},
        'subtitle': {'en': 'A server'},
        'serverdescription': {'en': 'Desc'},
        'servermediadburl': 'https://circles.eme.world/site/mediadb',
        'baseurl': 'https://circles.eme.world',
        'hostmachine': {'id': 'm51', 'name': {'en': 'm51'}},
        'emeaiprofessional': [
          {'id': 'AaKfDnCIwC_PN3wuaW48', 'name': {'en': 'Level Up'}},
        ],
        'membercount': '3',
        'serverfunction': 'community',
      });

      expect(record.id, 'AaKfDs7XwC_PN3wuaW4-');
      expect(record.name, 'Circles');
      expect(record.hostMachine?.id, 'm51');
      expect(record.baseUrl, 'https://circles.eme.world');
      expect(record.aiProfessionals.single.name, 'Level Up');
      expect(record.memberCount, 3);
    });

    test('handles missing and plain-string fields', () {
      final record = EmeserverRecord.fromJson({'id': 'x', 'name': 'Plain'});
      expect(record.name, 'Plain');
      expect(record.hostMachine, isNull);
      expect(record.aiProfessionals, isEmpty);
      expect(record.memberCount, 0);
    });
  });

  group('serverStatus parsing', () {
    test('parses the list reference shape the server stores', () {
      final record = EmeserverRecord.fromJson({
        'id': 'a',
        'name': 'A',
        'serverstatus': {'id': 'created', 'name': {'en': 'Created'}},
      });
      expect(record.serverStatus?.id, 'created');
      expect(record.serverStatus?.name, 'Created');
    });

    test('parses a plain string id', () {
      final record = EmeserverRecord.fromJson({
        'id': 'a',
        'name': 'A',
        'serverstatus': 'paying',
      });
      expect(record.serverStatus?.id, 'paying');
      expect(record.serverStatus?.name, 'paying');
    });

    test('missing, null or empty status is null', () {
      expect(
        EmeserverRecord.fromJson({'id': 'a', 'name': 'A'}).serverStatus,
        isNull,
      );
      expect(
        EmeserverRecord.fromJson(
          {'id': 'a', 'name': 'A', 'serverstatus': null},
        ).serverStatus,
        isNull,
      );
      expect(
        EmeserverRecord.fromJson(
          {'id': 'a', 'name': 'A', 'serverstatus': ''},
        ).serverStatus,
        isNull,
      );
    });
  });

  group('chatUrl', () {
    test('points at the base URL on port 50000', () {
      final record = EmeserverRecord.fromJson({
        'id': 'a',
        'name': 'A',
        'baseurl': 'https://circles.eme.world',
      });
      expect(record.chatUrl, 'https://circles.eme.world:50000');
    });

    test('drops any existing port or path', () {
      final record = EmeserverRecord.fromJson({
        'id': 'a',
        'name': 'A',
        'baseurl': 'https://example.com:8443/site/mediadb',
      });
      expect(record.chatUrl, 'https://example.com:50000');
    });

    test('adds https when no scheme is given', () {
      final record = EmeserverRecord.fromJson({
        'id': 'a',
        'name': 'A',
        'baseurl': 'example.com',
      });
      expect(record.chatUrl, 'https://example.com:50000');
    });

    test('empty when no base URL is set', () {
      expect(EmeserverRecord.fromJson({'id': 'a', 'name': 'A'}).chatUrl, '');
      expect(
        EmeserverRecord.fromJson(
          {'id': 'a', 'name': 'A', 'baseurl': '   '},
        ).chatUrl,
        '',
      );
    });
  });

  group('association rule', () {
    test('server referencing an AiProfessional is associated', () {
      final record = EmeserverRecord.fromJson({
        'id': 'a',
        'name': 'A',
        'emeaiprofessional': [
          {'id': 'p1', 'name': 'Pro'},
        ],
      });
      expect(
        record.associatedWith(hostIdsOfProfessionals: const {}),
        isTrue,
      );
    });

    test('server on a professional deployment host is associated', () {
      final record = EmeserverRecord.fromJson({
        'id': 'b',
        'name': 'B',
        'hostmachine': {'id': 'm51', 'name': 'm51'},
      });
      expect(
        record.associatedWith(hostIdsOfProfessionals: const {'m51'}),
        isTrue,
      );
      expect(
        record.associatedWith(hostIdsOfProfessionals: const {'m12'}),
        isFalse,
      );
    });

    test('legacy server without both is not associated', () {
      final record =
          EmeserverRecord.fromJson({'id': 'c', 'name': 'C'});
      expect(
        record.associatedWith(hostIdsOfProfessionals: const {'m51'}),
        isFalse,
      );
    });
  });
}
