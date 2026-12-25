import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Google's own road map for our map screens, through the Map Tiles API.
///
/// The key comes from the build (`--dart-define=GOOGLE_MAPS_KEY=...`, kept in
/// GitHub Secrets). Without one, or when Google refuses it, [source] says so and
/// the maps fall back to OpenStreetMap instead of showing an empty page.
class GoogleTiles {
  GoogleTiles({this.key = _key, this.bundleId = _bundleId, http.Client? client}) : _client = client ?? http.Client();

  static const _key = String.fromEnvironment('GOOGLE_MAPS_KEY');
  static const _bundleId = String.fromEnvironment('IOS_BUNDLE_ID', defaultValue: 'app.yallanetla3.ios');
  static GoogleTiles instance = GoogleTiles();

  final String key, bundleId;
  final http.Client _client;
  final _sessions = <String, ({String token, DateTime expiry})>{};

  /// Google refused the key or its daily limit is used up: OpenStreetMap until the app restarts.
  final refused = ValueNotifier<bool>(false);

  /// The map on screen is Google's, so the credit must be too.
  final showing = ValueNotifier<bool>(false);

  /// Google's data credit for what is on screen, shown beside its name.
  final copyright = ValueNotifier<String>('');

  bool get available => key.isNotEmpty && !refused.value;

  /// Lets the key be restricted to this iPhone app in Google Cloud.
  Map<String, String> get headers =>
      {if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) 'X-Ios-Bundle-Identifier': bundleId};

  static bool isRefusal(int status) => status == 401 || status == 403 || status == 429;

  String _id(bool dark, bool english) => '$dark/$english';

  /// A tile address for this look and language when a session is ready.
  String? urlFor({required bool dark, required bool english}) {
    final s = _sessions[_id(dark, english)];
    if (!available || s == null || !s.expiry.isAfter(DateTime.now())) return null;
    return 'https://tile.googleapis.com/v1/2dtiles/{z}/{x}/{y}?session=${s.token}&key=$key';
  }

  /// Asks Google for a session (they last about two weeks). Throws when offline,
  /// and turns [refused] on when the key does not work.
  Future<void> open({required bool dark, required bool english}) async {
    if (!available || urlFor(dark: dark, english: english) != null) return;
    final res = await _client
        .post(Uri.https('tile.googleapis.com', '/v1/createSession', {'key': key}),
            headers: {'content-type': 'application/json', ...headers},
            body: jsonEncode({
              'mapType': 'roadmap',
              'language': english ? 'en-US' : 'ar',
              'region': 'IQ',
              'scale': 'scaleFactor2x',
              'highDpi': true,
              'styles': dark ? _night : _paper,
            }))
        .timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) {
      if (res.statusCode == 400 || isRefusal(res.statusCode)) refused.value = true;
      throw http.ClientException('Google map session: ${res.statusCode}');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    _sessions[_id(dark, english)] = (
      token: data['session'] as String,
      expiry: switch (int.tryParse('${data['expiry']}')) {
        final seconds? => DateTime.fromMillisecondsSinceEpoch(seconds * 1000).subtract(const Duration(hours: 1)),
        null => DateTime.now().add(const Duration(hours: 12)),
      },
    );
  }

  Future<void> credit(
      {required bool dark,
      required bool english,
      required int zoom,
      required double north,
      required double south,
      required double east,
      required double west}) async {
    final s = _sessions[_id(dark, english)];
    if (!available || s == null) return;
    try {
      final res = await _client
          .get(
              Uri.https('tile.googleapis.com', '/tile/v1/viewport', {
                'session': s.token,
                'key': key,
                'zoom': '$zoom',
                'north': '$north',
                'south': '$south',
                'east': '$east',
                'west': '$west',
              }),
              headers: headers)
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) copyright.value = '${(jsonDecode(res.body) as Map)['copyright'] ?? ''}';
    } catch (_) {
      // the credit already on screen stays
    }
  }

  // Google's map in the colours of the owner's map image: cream land, blue river, green parks.
  static const _paper = [
    {
      'featureType': 'landscape',
      'elementType': 'geometry',
      'stylers': [
        {'color': '#f1e9e0'}
      ]
    },
    {
      'featureType': 'water',
      'elementType': 'geometry',
      'stylers': [
        {'color': '#93c3e8'}
      ]
    },
    {
      'featureType': 'poi.park',
      'elementType': 'geometry',
      'stylers': [
        {'color': '#c6dfa8'}
      ]
    },
    {
      'featureType': 'road',
      'elementType': 'geometry',
      'stylers': [
        {'color': '#ffffff'}
      ]
    },
    {
      'featureType': 'road.highway',
      'elementType': 'geometry',
      'stylers': [
        {'color': '#d9dae8'}
      ]
    },
    {
      'featureType': 'poi.business',
      'stylers': [
        {'visibility': 'off'}
      ]
    },
    {
      'featureType': 'transit',
      'stylers': [
        {'visibility': 'off'}
      ]
    },
  ];

  static const _night = [
    {
      'elementType': 'geometry',
      'stylers': [
        {'color': '#1b2233'}
      ]
    },
    {
      'elementType': 'labels.text.fill',
      'stylers': [
        {'color': '#b4bdd3'}
      ]
    },
    {
      'elementType': 'labels.text.stroke',
      'stylers': [
        {'color': '#1b2233'}
      ]
    },
    {
      'featureType': 'road',
      'elementType': 'geometry',
      'stylers': [
        {'color': '#38435c'}
      ]
    },
    {
      'featureType': 'road.highway',
      'elementType': 'geometry',
      'stylers': [
        {'color': '#4d5b7c'}
      ]
    },
    {
      'featureType': 'water',
      'elementType': 'geometry',
      'stylers': [
        {'color': '#0d1830'}
      ]
    },
    {
      'featureType': 'poi.business',
      'stylers': [
        {'visibility': 'off'}
      ]
    },
    {
      'featureType': 'transit',
      'stylers': [
        {'visibility': 'off'}
      ]
    },
  ];
}
