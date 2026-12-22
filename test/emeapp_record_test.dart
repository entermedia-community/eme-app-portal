import 'package:eme_app_portal/models/emeapp_record.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('EmeappRecord.fromJson', () {
    test('parses a full row', () {
      final record = EmeappRecord.fromJson({
        'id': 'AaKfvYLNwC_PN3wuaW-I',
        'name': {'en': 'Financial'},
        'longcaption': {'en': 'Track expenses and income'},
        'apppath': '/site/circles-finance',
        'emeserver': [
          {'id': 'AaKfDs7XwC_PN3wuaW4-', 'name': 'Circles'},
        ],
      });

      expect(record.id, 'AaKfvYLNwC_PN3wuaW-I');
      expect(record.name, 'Financial');
      expect(record.description, 'Track expenses and income');
      expect(record.appPath, '/site/circles-finance');
      expect(record.servers.single.id, 'AaKfDs7XwC_PN3wuaW4-');
      expect(record.servers.single.name, 'Circles');
    });

    test('handles missing fields', () {
      final record = EmeappRecord.fromJson({'id': 'x'});
      expect(record.name, '');
      expect(record.description, '');
      expect(record.appPath, '');
      expect(record.servers, isEmpty);
    });
  });

  group('slug', () {
    test('lowercases and hyphenates the name', () {
      expect(EmeappRecord.slug('Portal'), 'portal');
      expect(EmeappRecord.slug('My New App'), 'my-new-app');
      expect(EmeappRecord.slug('some_app'), 'some-app');
      expect(EmeappRecord.slug('  Padded  '), 'padded');
    });
  });

  group('path and urlFor', () {
    test('path is /site/<slug> when no apppath is set', () {
      final record = EmeappRecord(id: 'a', name: 'Financial');
      expect(record.path, '/site/financial');
    });

    test('path uses apppath when set', () {
      final record =
          EmeappRecord(id: 'a', name: 'Financial', appPath: '/site/finance');
      expect(record.path, '/site/finance');
    });

    test('path normalizes a missing leading or extra trailing slash', () {
      expect(EmeappRecord(id: 'a', name: 'A', appPath: 'site/x').path,
          '/site/x');
      expect(EmeappRecord(id: 'a', name: 'A', appPath: '/site/x/').path,
          '/site/x');
    });

    test('urlFor joins the server base URL with the path', () {
      final record = EmeappRecord(id: 'a', name: 'Portal');
      expect(
        record.urlFor('https://circles.eme.world'),
        'https://circles.eme.world/site/portal',
      );
    });

    test('urlFor adds https when no scheme is given', () {
      final record = EmeappRecord(id: 'a', name: 'Portal');
      expect(
        record.urlFor('circles.eme.world'),
        'https://circles.eme.world/site/portal',
      );
    });

    test('urlFor drops any path or port on the base URL', () {
      final record = EmeappRecord(id: 'a', name: 'Portal');
      expect(
        record.urlFor('https://example.com:8443/site/mediadb'),
        'https://example.com/site/portal',
      );
    });

    test('urlFor is empty without a usable base URL', () {
      final record = EmeappRecord(id: 'a', name: 'Portal');
      expect(record.urlFor(''), '');
      expect(record.urlFor('   '), '');
    });
  });
}