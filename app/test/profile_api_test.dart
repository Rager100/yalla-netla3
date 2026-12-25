import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/services/supabase_service.dart';

// Use the real Supabase Dart client against an ephemeral loopback HTTP server.
// No credentials, user sessions or network calls to the production project.
class _Member extends Repository {
  _Member(super.client);

  @override
  User get currentUser => const User(
      id: 'guest', appMetadata: {}, userMetadata: {}, aud: 'authenticated', createdAt: '2026-01-01');
}

void main() {
  late HttpServer server;
  late SupabaseClient client;
  late Repository repo;
  late List<(String, Map<String, dynamic>)> requests;

  var legacy = false;
  var repeated = false;
  setUp(() async {
    legacy = false;
    repeated = false;
    requests = [];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final raw = await utf8.decodeStream(request);
      final body =
          raw.isEmpty || raw == 'null' ? <String, dynamic>{} : jsonDecode(raw) as Map<String, dynamic>;
      final path = request.uri.path;
      requests.add((path, body));
      if (path == '/rest/v1/places' &&
          legacy &&
          request.uri.queryParameters['select']!.contains('accepts_bookings')) {
        request.response.statusCode = 400;
        request.response.headers.contentType = ContentType.json;
        request.response
            .write(jsonEncode({'code': '42703', 'message': 'column places.accepts_bookings does not exist'}));
        await request.response.close();
        return;
      }
      final value = switch (path) {
        '/rest/v1/places' => [
            {
              'id': 'cafe',
              'area': 'Baghdad',
              'name': 'Cafe',
              'type_label': 'Cafe',
              'category': 'cafe',
              if (!legacy && request.uri.queryParameters['select']!.contains('accepts_bookings'))
                'accepts_bookings': true
            }
          ],
        '/rest/v1/rpc/followed_profiles' => [
            {'id': 'contact', 'display_name': 'Ali', 'points': 42}
          ],
        '/rest/v1/rpc/friend_by_code' => body['p_code'] == 'ABC234'
            ? [
                {'id': 'contact', 'display_name': 'Ali', 'points': 42}
              ]
            : [],
        '/rest/v1/bookings' => [
            {
              'id': 'booking',
              'user_id': 'guest',
              'place_id': 'cafe',
              'booking_date': '2030-01-01',
              'booking_time': '11:00:00',
              'status': 'pending',
              'people': 2
            }
          ],
        '/rest/v1/rpc/booking_guest_names' => [
            {'id': 'guest', 'display_name': 'Sara'}
          ],
        '/rest/v1/reviews' => {'id': 'review'},
        '/rest/v1/points_ledger' => [
            if (!repeated) {'amount': 20}
          ],
        '/rest/v1/rpc/booking_attended' => 20,
        '/rest/v1/rpc/invite_status' => {'joined': 2, 'rewarded': 1, 'can_enter': true},
        '/rest/v1/rpc/use_invite' => null,
        _ => throw StateError('Unexpected request to $path')
      };
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode(value));
      await request.response.close();
    });
    client = SupabaseClient('http://127.0.0.1:${server.port}', 'local',
        authOptions: const AuthClientOptions(autoRefreshToken: false));
    repo = _Member(client);
  });
  tearDown(() async {
    await client.dispose();
    await server.close(force: true);
  });

  test('New directory reads the booking flag from the server', () async {
    expect((await repo.places()).single.acceptsBookings, isTrue);
    expect(requests.length, 1);
  });
  test('Directory stays visible and unbookable during the schema rollout', () async {
    legacy = true;
    expect((await repo.places()).single.acceptsBookings, isFalse);
    expect(requests.length, 2);
  });
  test('Contact search normalizes a code and handles missing matches', () async {
    expect((await repo.findByFriendCode(' abc234 '))?.name, 'Ali');
    expect(await repo.findByFriendCode('QQQQQQ'), isNull);
    expect(requests.first.$2, {'p_code': 'ABC234'});
  });
  test('Following uses the limited projection and skips guests', () async {
    expect(await Repository(client).following(), isEmpty);
    final friend = (await repo.following()).single;
    expect(friend.id, 'contact');
    expect(friend.points, 42);
    expect(requests.single.$1, '/rest/v1/rpc/followed_profiles');
  });
  test('Owners resolve guest names for only the selected venue', () async {
    final booking = (await repo.venueBookings('cafe')).single;
    expect(booking.$1.id, 'booking');
    expect(booking.$2, 'Sara');
    expect(requests.last.$1, '/rest/v1/rpc/booking_guest_names');
    expect(requests.last.$2, {'p_place': 'cafe'});
  });
  test('Arrival and invites go through their own database functions', () async {
    expect(await repo.bookingAttended('booking'), 20);
    expect(await repo.inviteStatus(), (joined: 2, rewarded: 1, canEnter: true));
    await repo.useInvite(' abc234 ');
    expect(requests.map((r) => r.$1.split('/').last), ['booking_attended', 'invite_status', 'use_invite']);
    expect(requests.first.$2, {'p_id': 'booking'});
    expect(requests.last.$2, {'p_code': 'ABC234'});
  });
  test('A review reports the points the database gave, none when written again', () async {
    Future<int> write() => repo.addReview(placeId: 'cafe', rating: 5, body: 'Good coffee and service');
    expect(await write(), 20);
    repeated = true;
    expect(await write(), 0);
    expect(reviewThanks(0), isNot(contains('0')));
  });
}
