import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:yalla_netla3/services/google_tiles.dart';

void main() {
  final expiry = DateTime.now().add(const Duration(days: 14)).millisecondsSinceEpoch ~/ 1000;

  test('Opens one Google session per look and language, and shows its credit', () async {
    final bodies = <Map>[];
    final g = GoogleTiles(
        key: 'k',
        client: MockClient((r) async {
          if (r.url.path == '/tile/v1/viewport') return http.Response('{"copyright": "Map data 2026"}', 200);
          bodies.add(jsonDecode(r.body) as Map);
          return http.Response('{"session": "s${bodies.length}", "expiry": "$expiry"}', 200);
        }));
    expect(g.urlFor(dark: false, english: false), isNull);
    await g.open(dark: false, english: false);
    await g.open(dark: false, english: false);
    await g.open(dark: true, english: true);
    expect(bodies.map((b) => b['language']), ['ar', 'en-US']);
    expect(g.urlFor(dark: false, english: false), contains('session=s1&key=k'));
    expect(g.urlFor(dark: true, english: true), contains('session=s2&key=k'));
    await g.credit(dark: true, english: true, zoom: 12, north: 34, south: 33, east: 45, west: 44);
    expect(g.copyright.value, 'Map data 2026');
  });

  test('Falls back when there is no key or Google refuses it, but not when offline', () async {
    expect(GoogleTiles(key: '').available, isFalse);
    final bad = GoogleTiles(key: 'k', client: MockClient((_) async => http.Response('{}', 403)));
    await expectLater(bad.open(dark: false, english: false), throwsA(isA<http.ClientException>()));
    expect(bad.available, isFalse);
    final offline = GoogleTiles(key: 'k', client: MockClient((_) async => throw http.ClientException('offline')));
    await expectLater(offline.open(dark: false, english: false), throwsA(isA<http.ClientException>()));
    expect(offline.available, isTrue);
  });
}
