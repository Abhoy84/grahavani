import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// A place found online (OpenStreetMap).
class OnlinePlace {
  const OnlinePlace({
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.country,
    this.district = '',
    this.state = '',
    this.kind = '',
  });

  final String name;
  final double latitude;
  final double longitude;

  /// Block, tehsil or district (OSM "county"), when known.
  final String district;
  final String state;
  final String country;

  /// OSM place type: city, town, village, hamlet, suburb...
  final String kind;

  /// e.g. "Digha, Ramnagar-I, West Bengal, India".
  String get displayName =>
      [name, district, state, country].where((s) => s.isNotEmpty).join(', ');
}

class OnlineSearchException implements Exception {
  const OnlineSearchException(this.message, {this.offline = false});

  final String message;

  /// True when there seems to be no (usable) internet connection, so the
  /// screen should quietly fall back to the places saved on the phone.
  final bool offline;

  @override
  String toString() => message;
}

/// Online place search, used when a place is not in the offline list.
abstract class OnlinePlaceSearch {
  /// Throws [OnlineSearchException] with a friendly message.
  Future<List<OnlinePlace>> search(String query);
}

/// OpenStreetMap search through Photon (photon.komoot.io): free, no key.
///
/// PRIVACY: only the typed place name is sent. Fair use: the screen waits
/// until typing pauses, needs 3+ letters, and remembers earlier answers.
/// Data (c) OpenStreetMap contributors, ODbL.
class PhotonPlaceSearch implements OnlinePlaceSearch {
  PhotonPlaceSearch({http.Client? client, this.timeout = const Duration(seconds: 12)})
      : _client = client ?? http.Client();

  final http.Client _client;
  final Duration timeout;

  static const _host = 'photon.komoot.io';

  /// Settlement types worth offering as a birth place.
  static const _settlements = {
    'city', 'town', 'village', 'hamlet', 'suburb', 'quarter', 'neighbourhood',
    'locality', 'isolated_dwelling', 'municipality', 'borough',
  };

  @override
  Future<List<OnlinePlace>> search(String query) async {
    final q = query.trim();
    if (q.length < 2) return const [];
    final uri = Uri.https(_host, '/api/', {
      'q': q,
      'limit': '15',
      'lang': 'en',
      'osm_tag': 'place',
    });
    final http.Response res;
    try {
      res = await _client
          .get(uri, headers: {'User-Agent': 'Grahavani/1.0 (Flutter; place search)'})
          .timeout(timeout);
    } on TimeoutException {
      throw const OnlineSearchException('The online search took too long.', offline: true);
    } catch (_) {
      throw const OnlineSearchException(
          'Could not reach the online search. Please check your internet connection.',
          offline: true);
    }
    if (res.statusCode != 200) {
      throw const OnlineSearchException('The online search is not available right now. Please try later.');
    }
    return parse(res.body);
  }

  /// Parses a Photon GeoJSON response, keeping settlements only.
  static List<OnlinePlace> parse(String body) {
    final Object? json;
    try {
      json = jsonDecode(body);
    } catch (_) {
      throw const OnlineSearchException('The online search sent an unexpected reply.');
    }
    final features = (json is Map ? json['features'] : null);
    if (features is! List) return const [];
    final out = <OnlinePlace>[];
    final seen = <String>{};
    for (final f in features) {
      if (f is! Map) continue;
      final p = f['properties'];
      final coords = (f['geometry'] is Map) ? (f['geometry'] as Map)['coordinates'] : null;
      if (p is! Map || coords is! List || coords.length < 2) continue;
      if (p['osm_key'] != 'place' || !_settlements.contains(p['osm_value'])) continue;
      final name = (p['name'] as String?)?.trim() ?? '';
      if (name.isEmpty) continue;
      final place = OnlinePlace(
        name: name,
        latitude: (coords[1] as num).toDouble(),
        longitude: (coords[0] as num).toDouble(),
        district: ((p['county'] ?? p['district'] ?? '') as String).trim(),
        state: ((p['state'] ?? '') as String).trim(),
        country: ((p['country'] ?? '') as String).trim(),
        kind: (p['osm_value'] as String?) ?? '',
      );
      // The same place can come back twice (for example as town and suburb).
      if (seen.add('${place.displayName}|${place.latitude.toStringAsFixed(2)}')) out.add(place);
    }
    return out;
  }
}
