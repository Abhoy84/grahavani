import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:grahavani/data/geo/city_repository.dart';
import 'package:grahavani/data/geo/online_place_search.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// A Photon reply shaped like the real one for "Digha" (Nov 2026).
Map<String, dynamic> feature(String name, String key, String value,
        {String? county, String state = 'West Bengal', String country = 'India', double lat = 21.6225, double lon = 87.5069}) =>
    {
      'type': 'Feature',
      'geometry': {'type': 'Point', 'coordinates': [lon, lat]},
      'properties': {
        'name': name,
        'osm_key': key,
        'osm_value': value,
        'county': ?county,
        'state': state,
        'country': country,
        'countrycode': 'IN',
      },
    };

String reply(List<Map<String, dynamic>> features) =>
    jsonEncode({'type': 'FeatureCollection', 'features': features});

void main() {
  group('Photon parsing', () {
    test('keeps towns and villages, drops stations and districts, removes duplicates', () {
      final places = PhotonPlaceSearch.parse(reply([
        feature('Digha', 'railway', 'station', county: 'Ramnagar-I'),
        feature('Digha', 'place', 'town', county: 'Ramnagar-I'),
        feature('Digha', 'place', 'town', county: 'Ramnagar-I', lat: 21.6226),
        feature('Ramnagar-I', 'boundary', 'administrative'),
        feature('Ramnagar', 'place', 'village', county: 'Ramnagar-I', lat: 21.6819, lon: 87.5703),
        feature('Digha', 'place', 'suburb', county: 'Patna Rural', state: 'Bihar', lat: 25.6442, lon: 85.0907),
      ]));
      expect(places.map((p) => p.displayName), [
        'Digha, Ramnagar-I, West Bengal, India',
        'Ramnagar, Ramnagar-I, West Bengal, India',
        'Digha, Patna Rural, Bihar, India',
      ]);
      expect(places.first.latitude, closeTo(21.6225, 1e-9));
      expect(places.first.longitude, closeTo(87.5069, 1e-9));
      expect(places.first.kind, 'town');
    });

    test('a place without a district still reads well', () {
      final p = PhotonPlaceSearch.parse(reply([feature('Contai', 'place', 'town')])).single;
      expect(p.displayName, 'Contai, West Bengal, India');
    });

    test('an empty or odd reply gives no places; non-JSON is an error', () {
      expect(PhotonPlaceSearch.parse(reply([])), isEmpty);
      expect(PhotonPlaceSearch.parse('{"something": "else"}'), isEmpty);
      expect(() => PhotonPlaceSearch.parse('<html>busy</html>'), throwsA(isA<OnlineSearchException>()));
    });
  });

  group('Photon requests', () {
    test('sends only the typed name (plus fixed options) to photon.komoot.io', () async {
      late http.Request seen;
      final client = MockClient((req) async {
        seen = req;
        return http.Response(reply([feature('Digha', 'place', 'town', county: 'Ramnagar-I')]), 200);
      });
      final found = await PhotonPlaceSearch(client: client).search('  Digha  ');
      expect(found.single.name, 'Digha');
      expect(seen.method, 'GET');
      expect(seen.url.host, 'photon.komoot.io');
      expect(seen.url.queryParameters, {'q': 'Digha', 'limit': '15', 'lang': 'en', 'osm_tag': 'place'});
      expect(seen.headers['User-Agent'], startsWith('Grahavani/'));
      expect(seen.body, isEmpty);
    });

    test('a one-letter query does not call the server', () async {
      var calls = 0;
      final client = MockClient((_) async {
        calls++;
        return http.Response(reply([]), 200);
      });
      expect(await PhotonPlaceSearch(client: client).search(' D '), isEmpty);
      expect(calls, 0);
    });

    test('no internet and timeouts are marked offline; a busy server is not', () async {
      Future<bool?> offline(MockClient c) async {
        try {
          await PhotonPlaceSearch(client: c, timeout: const Duration(milliseconds: 50)).search('Digha');
          return null;
        } on OnlineSearchException catch (e) {
          return e.offline;
        }
      }

      expect(await offline(MockClient((_) async => throw const SocketException('no route'))), isTrue);
      expect(await offline(MockClient((_) => Completer<http.Response>().future)), isTrue);
      expect(await offline(MockClient((_) async => http.Response('busy', 503))), isFalse);
    });

    test('server errors, no internet and timeouts become friendly messages', () async {
      Future<String> msg(MockClient c, {Duration timeout = const Duration(seconds: 5)}) async {
        try {
          await PhotonPlaceSearch(client: c, timeout: timeout).search('Digha');
          return 'no error';
        } on OnlineSearchException catch (e) {
          return e.message;
        }
      }

      expect(await msg(MockClient((_) async => http.Response('busy', 503))), contains('not available right now'));
      expect(await msg(MockClient((_) async => throw const SocketException('no route'))),
          contains('internet connection'));
      expect(
        await msg(
          MockClient((_) => Completer<http.Response>().future),
          timeout: const Duration(milliseconds: 50),
        ),
        contains('took too long'),
      );
    });
  });

  group('time zone of a point from the nearest known city', () {
    late CityRepository repo;
    setUpAll(() {
      repo = CityRepository(CityRepository.parseTsv(File(CityRepository.assetPath).readAsStringSync()));
    });

    test('Digha (not in the offline list) gets India\'s time zone from a nearby town', () {
      final c = repo.nearest(21.6225, 87.5069, country: 'India')!;
      expect(c.timezoneId, 'Asia/Kolkata');
      expect(c.country, 'India');
      expect(CityRepository.distanceKm(21.6225, 87.5069, c.latitude, c.longitude), lessThan(60));
    });

    test('a village just inside Bangladesh gets Dhaka time, not Kolkata time', () {
      // Near Benapole, a few km from the Indian border town of Bangaon.
      const lat = 23.04, lon = 88.89;
      expect(repo.nearest(lat, lon, country: 'Bangladesh')!.timezoneId, 'Asia/Dhaka');
    });

    test('without a country the nearest city wins; an unknown country falls back to it', () {
      final any = repo.nearest(22.57, 88.36)!;
      expect(any.name, 'Kolkata');
      expect(repo.nearest(22.57, 88.36, country: 'Atlantis')!.name, 'Kolkata');
    });

    test('distances are right', () {
      // Kolkata to Delhi is about 1,300 km.
      expect(CityRepository.distanceKm(22.5726, 88.3639, 28.6139, 77.2090), closeTo(1305, 15));
      expect(CityRepository.distanceKm(10, 20, 10, 20), 0);
    });
  });
}
